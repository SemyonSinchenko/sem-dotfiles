;; Tests for bin/sem-audit (parsers and classification; no host needed).
;;   bb tests/audit/sem_audit_test.clj
(require '[clojure.test :refer [deftest is run-tests]]
         '[babashka.fs :as fs])

(load-file (str (fs/path (-> *file* fs/absolutize fs/parent fs/parent fs/parent) "bin" "sem-audit")))

(in-ns 'user)
(alias 'a 'sem-audit)

(deftest ss-line
  (is (= {:proto "tcp" :local "127.0.0.1:11434" :port 11434 :name "ollama" :pid 1234}
         (a/parse-ss-line
          "tcp   LISTEN 0      4096       127.0.0.1:11434      0.0.0.0:*    users:((\"ollama\",pid=1234,fd=3))")))
  (is (= {:proto "tcp" :local "127.0.0.1:7332" :port 7332 :name "python3" :pid 7}
         (a/parse-ss-line
          "LISTEN 0      128        127.0.0.1:7332       0.0.0.0:*    users:((\"python3\",pid=7,fd=3))")))
  (is (= {:proto "tcp" :local "[::1]:631" :port 631 :name nil :pid nil}
         (a/parse-ss-line "tcp   LISTEN 0      4096           [::1]:631         [::]:*"))))

(deftest systemctl-show
  (is (= [{"Id" "ollama.service" "FragmentPath" "/etc/systemd/system/ollama.service"
           "SourcePath" "" "ExecStart" "{ path=/usr/local/bin/ollama ; argv[]=/usr/local/bin/ollama serve ; }"}
          {"Id" "cups.service" "FragmentPath" "/usr/lib/systemd/system/cups.service"}]
         (a/parse-show (str "Id=ollama.service\nFragmentPath=/etc/systemd/system/ollama.service\nSourcePath=\n"
                            "ExecStart={ path=/usr/local/bin/ollama ; argv[]=/usr/local/bin/ollama serve ; }\n\n"
                            "Id=cups.service\nFragmentPath=/usr/lib/systemd/system/cups.service\n"))))
  (is (= "/usr/local/bin/ollama"
         (a/exec-path "{ path=/usr/local/bin/ollama ; argv[]=/usr/local/bin/ollama serve ; }"))))

(deftest origins
  (let [bb (str (fs/which "bb"))]
    (when (a/store? (a/real-path bb))
      (is (= :guix (:kind (a/origin bb))))))
  (let [tmp (str (fs/create-temp-file))]
    (is (= :unknown (:kind (a/origin tmp))))
    (fs/delete tmp)))

(deftest transient-units
  (is (a/transient? "/run/user/1000/systemd/transient/dbus-:1.2-org.gnome.Identity@0.service"))
  (is (not (a/transient? "/etc/systemd/system/ollama.service")))
  (is (= (str (fs/which "bb")) (a/exec-path "{ path=bb ; argv[]=bb ; }"))))

(deftest ports-registry
  (is (contains? (a/registered-ports) 7332))
  (is (contains? (a/registered-ports) 631)))

(deftest allowlist
  (let [allow (a/parse-allow (str ";; comment\n"
                                  "(allow \"~/.local/bin/run-*\" :reason \"launchers\")\n"
                                  "(allow \"org.example.App (user, flathub)\")\n")
                             "/home/u")
        fs [(a/finding "bins" false "/home/u/.local/bin/run-claude" "[unknown] ")
            (a/finding "bins" false "/home/u/.local/bin/runner" "[unknown] ")
            (a/finding "bins" false "/home/u/.local/bin/x/run-y" "[unknown] ")
            (a/finding "flatpak" false "org.example.App (user, flathub)" "")
            (a/finding "bins" :skip "/home/u/.local/bin/run-pi" "")]
        out (vec (a/apply-allow fs allow))]
    (is (= [true false false true :skip] (mapv :ok out)))
    (is (= "allowed (~/.local/bin/run-*): launchers" (:detail (out 0)))))
  (is (thrown? clojure.lang.ExceptionInfo
               (doall (a/parse-allow "(allow 42)" "/h"))))
  (is (seq (a/allowlist)) "home/audit-allow.sexp is read"))

(let [{:keys [fail error]} (run-tests 'user)]
  (System/exit (if (zero? (+ fail error)) 0 1)))
