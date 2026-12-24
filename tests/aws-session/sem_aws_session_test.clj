;; Tests for bin/sem-aws-session: the pure parts, and up/down against a
;; fake `aws' (tests/aws-session/fake-aws) that logs its calls and answers
;; with canned JSON.  No network, no AWS account.
;;   bb tests/aws-session/sem_aws_session_test.clj
(require '[clojure.test :refer [deftest is testing run-tests]]
         '[babashka.fs :as fs]
         '[babashka.process :as p]
         '[cheshire.core :as json]
         '[clojure.string :as str])

(def root (-> *file* fs/absolutize fs/parent fs/parent fs/parent))
(def script (str (fs/path root "bin" "sem-aws-session")))
(load-file script)

(in-ns 'user)
(alias 's 'sem-aws-session)

(deftest names
  (is (s/valid-name? "lbug-bench"))
  (is (s/valid-name? "a1"))
  (is (not (s/valid-name? "Bench")))
  (is (not (s/valid-name? "-x")))
  (is (not (s/valid-name? "a b")))
  (is (not (s/valid-name? (apply str (repeat 32 "a")))))
  (is (not (s/valid-name? nil)))
  (is (= "sem-aws-x" (s/resource-name "x"))))

(deftest ami-and-arch
  (is (= "amd64" (s/arch-of ["i386" "x86_64"])))
  (is (= "arm64" (s/arch-of ["arm64"])))
  (is (= "/aws/service/canonical/ubuntu/server/24.04/stable/current/arm64/hvm/ebs-gp3/ami-id"
         (s/ami-parameter "arm64"))))

(deftest tags-and-policy
  (is (= "ResourceType=instance,Tags=[{Key=sem-aws-session,Value=x},{Key=Name,Value=sem-aws-x}]"
         (s/tag-spec "instance" "x")))
  (let [pol (s/agent-policy "arn:aws:ec2:eu-west-1:1:instance/i-1")]
    (is (= ["ec2:StartInstances" "ec2:StopInstances" "ec2:RebootInstances"
            "ec2:GetConsoleOutput"]
           (get-in pol ["Statement" 0 "Action"])))
    (is (= "arn:aws:ec2:eu-west-1:1:instance/i-1" (get-in pol ["Statement" 0 "Resource"])))
    (is (not-any? #(re-find #"Terminate|\*$" %)
                  (mapcat #(get % "Action") (get pol "Statement"))))))

(deftest args
  (is (= {:name "x" :type "m7g.large" :disk "50"}
         (s/parse-args ["x" "--type" "m7g.large" "--disk" "50"])))
  (is (thrown? clojure.lang.ExceptionInfo (s/parse-args ["x" "--bogus" "1"])))
  (is (thrown? clojure.lang.ExceptionInfo (s/parse-args ["x" "--type"])))
  (is (thrown? clojure.lang.ExceptionInfo (s/parse-args ["x" "y"])))
  (is (= {:name "x" :running true :disk "5"} (s/parse-args ["x" "--running" "--disk" "5"]))))

(deftest json-file
  (let [text (s/session-json "x" {:key-id "AKIA" :secret "S" :region "eu-west-1"
                                  :instance-id "i-1" :type "c7i.4xlarge" :disk 300
                                  :host "1.2.3.4" :user "ubuntu" :private-key "K\n"})
        m (json/parse-string text)]
    ;; key order of the text (a parsed map has none)
    (is (= ["NOTE" "AWS_ACCESS_KEY_ID" "AWS_SECRET_ACCESS_KEY" "AWS_DEFAULT_REGION"
            "INSTANCE_ID" "INSTANCE_TYPE" "DISK_GB" "SSH_HOST" "SSH_USER" "SSH_PRIVATE_KEY"]
           (map second (re-seq #"\"([A-Z_]+)\" :" text))))
    (is (= 300 (get m "DISK_GB")))
    (is (str/includes? (get m "NOTE") "sem-aws-session down x"))))

;; ---------------------------------------------------------------- flow

(defn run-script
  "Run the script with the fake aws first on PATH; [exit stderr]."
  [dir log state & args]
  (let [r (apply p/sh {:dir (str dir)
                       :extra-env {"PATH" (str (fs/path root "tests" "aws-session") ":"
                                               (System/getenv "PATH"))
                                   "FAKE_AWS_LOG" (str log)
                                   "FAKE_AWS_STATE" (str state)
                                   ;; the human's CLI default; sessions ignore it
                                   "AWS_DEFAULT_REGION" "us-east-1"}}
                 "bb" script args)]
    [(:exit r) (:err r)]))

(defn all-calls [log]
  (if (fs/exists? log) (str/split-lines (slurp (str log))) []))

(defn calls
  "The AWS calls of a run, without the one credentials lookup."
  [log]
  (remove #(str/starts-with? % "configure export-credentials") (all-calls log)))

(deftest credentials
  (is (= {"AWS_ACCESS_KEY_ID" "A" "AWS_SECRET_ACCESS_KEY" "S"}
         (s/credentials-env {"Version" 1 "AccessKeyId" "A" "SecretAccessKey" "S"})))
  (is (= "T" (get (s/credentials-env {"AccessKeyId" "A" "SecretAccessKey" "S"
                                      "SessionToken" "T"})
                  "AWS_SESSION_TOKEN"))))

(deftest up-then-down
  (let [dir (fs/create-temp-dir)
        log (fs/path dir "aws.log")
        state (fs/path dir "aws.state")
        f (fs/path dir ".aws-sessions" "t1.json")]
    (testing "up"
      (let [[exit err] (run-script dir log state "up" "t1"
                                   "--type" "m7g.large" "--disk" "40")]
        (is (= 0 exit) err)
        (is (fs/exists? f))
        (is (= "rw-------" (fs/posix->str (fs/posix-file-permissions f))))
        (is (= "*\n" (slurp (str (fs/path dir ".aws-sessions" ".gitignore")))))
        (let [m (json/parse-string (slurp (str f)))]
          (is (= "i-0fake" (get m "INSTANCE_ID")))
          (is (= "203.0.113.7" (get m "SSH_HOST")))
          (is (= "AKIAFAKE" (get m "AWS_ACCESS_KEY_ID")))
          (is (= 40 (get m "DISK_GB")))
          (is (str/starts-with? (get m "SSH_PRIVATE_KEY") "-----BEGIN OPENSSH PRIVATE KEY-----")))
        (let [c (calls log)]
          ;; arm64 type -> arm64 Ubuntu AMI
          (is (some #(str/includes? % "/current/arm64/hvm/ebs-gp3/ami-id") c))
          (is (some #(str/includes? % "--cidr 0.0.0.0/0") c))
          (is (some #(str/includes? % "\"VolumeSize\":40") c))
          (is (some #(str/includes? % "arn:aws:ec2:eu-west-1:123456789012:instance/i-0fake") c))
          (is (every? #(str/includes? % "--region eu-west-1") c))
          ;; KeePassXC is asked once; every call carries that key
          (is (= 1 (count (filter #(str/starts-with? % "configure export-credentials")
                                  (all-calls log)))))
          (is (every? #(str/ends-with? % "key=AKIAADMIN") c))
          ;; handed over stopped, after the first boot finished
          (let [idx (fn [x] (first (keep-indexed #(when (str/includes? %2 x) %1) c)))]
            (is (< (idx "wait instance-status-ok") (idx "stop-instances")
                   (idx "wait instance-stopped")))))))
    (testing "up refuses a second time"
      (let [[exit _] (run-script dir log state "up" "t1" "--ssh-from" "10.0.0.1/32")]
        (is (= 1 exit))))
    (testing "down"
      (fs/delete-if-exists log)
      (let [[exit err] (run-script dir log state "down" "t1")]
        (is (= 0 exit) err)
        (is (not (fs/exists? f)))
        (let [c (calls log)
              idx (fn [s] (first (keep-indexed #(when (str/includes? %2 s) %1) c)))]
          (doseq [s ["terminate-instances" "release-address" "delete-key-pair"
                     "delete-security-group" "delete-access-key" "delete-user-policy"
                     "delete-user "]]
            (is (idx s) s))
          ;; the instance goes before the group it uses
          (is (< (idx "wait instance-terminated") (idx "delete-security-group"))))))
    (testing "down again: nothing left, still fine"
      (let [[exit err] (run-script dir log state "down" "t1")]
        (is (= 0 exit) err)))
    (fs/delete-tree dir)))

(deftest up-running
  (let [dir (fs/create-temp-dir)
        log (fs/path dir "aws.log")
        state (fs/path dir "aws.state")]
    (let [[exit err] (run-script dir log state "up" "t3" "--running")]
      (is (= 0 exit) err)
      (is (not-any? #(str/includes? % "stop-instances") (calls log))))
    (fs/delete-tree dir)))

(deftest failed-up-cleans-up
  (let [dir (fs/create-temp-dir)
        log (fs/path dir "aws.log")
        state (fs/path dir "aws.state")]
    (spit (str state) "fail-run-instances\n")
    (let [[exit _] (run-script dir log state "up" "t2" "--ssh-from" "10.0.0.1/32" "--region" "us-west-2")]
      (is (= 1 exit))
      (is (not (fs/exists? (fs/path dir ".aws-sessions" "t2.json"))))
      (is (some #(str/includes? % "delete-security-group") (calls log)))
      (is (some #(str/includes? % "delete-key-pair") (calls log)))
      (is (some #(str/includes? % "--cidr 10.0.0.1/32") (calls log)))
      (is (every? #(str/includes? % "--region us-west-2") (calls log))))
    (fs/delete-tree dir)))

(let [{:keys [fail error]} (run-tests)]
  (System/exit (if (zero? (+ fail error)) 0 1)))
