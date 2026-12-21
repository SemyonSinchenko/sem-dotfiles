;;; sem/packages/rust-crates.scm — crate sources for cargo-build-system.
;;;
;;; Generated, then sorted and merged, from each application's Cargo.lock:
;;;   guix time-machine -C channels.scm -- import crate \
;;;     --lockfile=<crate>/Cargo.lock <crate>
;;; The crate archives come from crates.io; each hash is that of the archive.

(define-module (sem packages rust-crates)
  #:use-module (guix build-system cargo)
  #:export (lookup-cargo-inputs))

(define rust-addr2line-0.22.0
  (crate-source "addr2line" "0.22.0"
                "0y66f1sa27i9kvmlh76ynk60rxfrmkba9ja8x527h32wdb206ibf"))

(define rust-adler-1.0.2
  (crate-source "adler" "1.0.2"
                "1zim79cvzd5yrkzl3nyfx0avijwgk9fqv3yrscdy1cc79ih02qpj"))

(define rust-aho-corasick-0.7.20
  (crate-source "aho-corasick" "0.7.20"
                "1b3if3nav4qzgjz9bf75b2cv2h2yisrqfs0np70i38kgz4cn94yc"))

(define rust-aho-corasick-1.1.3
  (crate-source "aho-corasick" "1.1.3"
                "05mrpkvdgp5d20y2p989f187ry9diliijgwrs254fs9s1m1x6q4f"))

(define rust-ammonia-3.3.0
  (crate-source "ammonia" "3.3.0"
                "0w01hk3b2k3q53jny6n5l6ayck1qgki7wmannz4hbdwdhg3x3rk4"))

(define rust-ammonia-4.0.0
  (crate-source "ammonia" "4.0.0"
                "0nd432yg1cl9kj4i9c37a9hvwffayqh6zsvb4fmh31g5bsp9xf8s"))

(define rust-android-system-properties-0.1.5
  (crate-source "android_system_properties" "0.1.5"
                "04b3wrz12837j7mdczqd95b732gw5q7q66cv4yn4646lvccp57l1"))

(define rust-android-tzdata-0.1.1
  (crate-source "android-tzdata" "0.1.1"
                "1w7ynjxrfs97xg3qlcdns4kgfpwcdv824g611fq32cag4cdr96g9"))

(define rust-ansi-term-0.12.1
  (crate-source "ansi_term" "0.12.1"
                "1ljmkbilxgmhavxvxqa7qvm6f3fjggi7q2l3a72q9x0cxjvrnanm"))

(define rust-anstream-0.6.14
  (crate-source "anstream" "0.6.14"
                "0nx1vnfs2lil1sl14l49i6jvp6zpjczn85wxx4xw1ycafvx7b321"))

(define rust-anstyle-1.0.7
  (crate-source "anstyle" "1.0.7"
                "06qxmrba0xbhv07jpdvrdrhw1hjlb9icj88bqvlnissz9bqgr383"))

(define rust-anstyle-parse-0.2.4
  (crate-source "anstyle-parse" "0.2.4"
                "1m121pa4plpcb4g7xali2kv9njmgb3713q3fxf60b4jd0fli2fn0"))

(define rust-anstyle-query-1.1.0
  (crate-source "anstyle-query" "1.1.0"
                "14a3h3k541jmqm5s8hbdw8l0dcgkrryqwxgicm8x6623fvxnw65d"))

(define rust-anstyle-wincon-3.0.3
  (crate-source "anstyle-wincon" "3.0.3"
                "06gv2vbj4hvwb8fxqjmvabp5kx2w01cjgh86pd98y1mpzr4q98v1"))

(define rust-anyhow-1.0.70
  (crate-source "anyhow" "1.0.70"
                "1r1py8nk0xj6h21jgww8f0zazdvjimbnl1hiacj8i3cz1xgcxs3x"))

(define rust-anyhow-1.0.86
  (crate-source "anyhow" "1.0.86"
                "1nk301x8qhpdaks6a9zvcp7yakjqnczjmqndbg7vk4494d3d1ldk"))

(define rust-atty-0.2.14
  (crate-source "atty" "0.2.14"
                "1s7yslcs6a28c5vz7jwj63lkfgyx8mx99fdirlhi9lbhhzhrpcyr"))

(define rust-autocfg-1.1.0
  (crate-source "autocfg" "1.1.0"
                "1ylp3cb47ylzabimazvbz9ms6ap784zhb6syaz6c1jqpmcmq0s6l"))

(define rust-autocfg-1.3.0
  (crate-source "autocfg" "1.3.0"
                "1c3njkfzpil03k92q0mij5y1pkhhfr4j3bf0h53bgl2vs85lsjqc"))

(define rust-backtrace-0.3.73
  (crate-source "backtrace" "0.3.73"
                "02iffg2pkg5nc36pgml8il7f77s138hhjw9f9l56v5zqlilk5hjw"))

(define rust-base64-0.13.1
  (crate-source "base64" "0.13.1"
                "1s494mqmzjb766fy1kqlccgfg2sdcjb6hzbvzqv2jw65fdi5h6wy"))

(define rust-base64-0.21.7
  (crate-source "base64" "0.21.7"
                "0rw52yvsk75kar9wgqfwgb414kvil1gn7mqkrhn9zf1537mpsacx"))

(define rust-bitflags-1.3.2
  (crate-source "bitflags" "1.3.2"
                "12ki6w8gn1ldq7yz9y680llwk5gmrhrzszaa17g1sbrw2r2qvwxy"))

(define rust-bitflags-2.0.2
  (crate-source "bitflags" "2.0.2"
                "1hf0vwasgr3crjxx2794jnfkh0y9y7g4drkl0n5ynzg4rc7iwzs8"))

(define rust-bitflags-2.6.0
  (crate-source "bitflags" "2.6.0"
                "1pkidwzn3hnxlsl8zizh0bncgbjnw7c41cx7bby26ncbzmiznj5h"))

(define rust-block-buffer-0.10.4
  (crate-source "block-buffer" "0.10.4"
                "0w9sa2ypmrsqqvc20nhwr75wbb5cjr4kkyhpjm1z1lv2kdicfy1h"))

(define rust-bstr-1.4.0
  (crate-source "bstr" "1.4.0"
                "02bzi4cgmba496zzalh97wxbdzpg42kijjdc3vgwk3rfrh5jdm63"))

(define rust-bstr-1.9.1
  (crate-source "bstr" "1.9.1"
                "01ipr5rncw3kf4dyc1p2g00njn1df2b0xpviwhb8830iv77wbvq5"))

(define rust-bumpalo-3.12.0
  (crate-source "bumpalo" "3.12.0"
                "0damxqdgqqzp3zyfwvbrg5hzx39kqgxnxl3yyq3kk4ald0jiw9hd"))

(define rust-bumpalo-3.16.0
  (crate-source "bumpalo" "3.16.0"
                "0b015qb4knwanbdlp1x48pkb4pm57b8gidbhhhxr900q2wb6fabr"))

(define rust-byteorder-1.4.3
  (crate-source "byteorder" "1.4.3"
                "0456lv9xi1a5bcm32arknf33ikv76p3fr9yzki4lb2897p2qkh8l"))

(define rust-byteorder-1.5.0
  (crate-source "byteorder" "1.5.0"
                "0jzncxyf404mwqdbspihyzpkndfgda450l0893pz5xj685cg5l0z"))

(define rust-bytes-1.4.0
  (crate-source "bytes" "1.4.0"
                "1gkh3fk4fm9xv5znlib723h5md5sxsvbd5113sbxff6g1lmgvcl9"))

(define rust-bytes-1.6.1
  (crate-source "bytes" "1.6.1"
                "0lnryqfiymbq5mfflfmbsqvfnw80kkh36nk5kpiscgxb9ac1cad1"))

(define rust-cc-1.0.79
  (crate-source "cc" "1.0.79"
                "07x93b8zbf3xc2dggdd460xlk1wg8lxm6yflwddxj8b15030klsh"))

(define rust-cc-1.1.5
  (crate-source "cc" "1.1.5"
                "0lhhwg3k1x4m4rvjmy88p463ccd6m13jlnzj0h5wjlsn2pr78k1j"))

(define rust-cfg-if-1.0.0
  (crate-source "cfg-if" "1.0.0"
                "1za0vb97n4brpzpv8lsbnzmq5r8f2b0cpqqr0sy8h5bn751xxwds"))

(define rust-chrono-0.4.24
  (crate-source "chrono" "0.4.24"
                "0fv7idr8c7vdb0xi32w45a7pafnyzk7m0bknfggj5pva0qcmjg2f"))

(define rust-chrono-0.4.38
  (crate-source "chrono" "0.4.38"
                "009l8vc5p8750vn02z30mblg4pv2qhkbfizhfwmzc6vpy5nr67x2"))

(define rust-clap-2.34.0
  (crate-source "clap" "2.34.0"
                "071q5d8jfwbazi6zhik9xwpacx5i6kb2vkzy060vhf0c3120aqd0"))

(define rust-clap-4.1.12
  (crate-source "clap" "4.1.12"
                "0cdi681r7qhcccmr6srjs1rlzl9kkracyc1jh76lpyvimwc1kqkn"))

(define rust-clap-4.5.9
  (crate-source "clap" "4.5.9"
                "0ql4kc5nclygivr0711lzid3z3g26jf1ip3qda9zxhaldn2c3b34"))

(define rust-clap-builder-4.5.9
  (crate-source "clap_builder" "4.5.9"
                "0hp9xn5dnzr0xc8mancr7b3kqm1b9s74a8waybx7nbmscwykkf3g"))

(define rust-clap-complete-4.1.5
  (crate-source "clap_complete" "4.1.5"
                "1qg8liqhab7hzqyfdfdzhpbgsvzwjbvp4cgf06mz7jaspbm6ns1p"))

(define rust-clap-complete-4.5.8
  (crate-source "clap_complete" "4.5.8"
                "1bikzcnyl7bc79c1q1k2gvch4qba5f1f0l57v1w0pwxiqk2fjjsv"))

(define rust-clap-lex-0.3.3
  (crate-source "clap_lex" "0.3.3"
                "0ip688faib67iqqy96i0qss77virr42sib1afj63a7yb99x6ngq3"))

(define rust-clap-lex-0.7.1
  (crate-source "clap_lex" "0.7.1"
                "0w0fci2zp1bi2kqjnp14vdxsa0r34yjd35i845c8bmfvmc5wz0jb"))

(define rust-codespan-reporting-0.11.1
  (crate-source "codespan-reporting" "0.11.1"
                "0vkfay0aqk73d33kh79k1kqxx06ka22894xhqi89crnc6c6jff1m"))

(define rust-colorchoice-1.0.1
  (crate-source "colorchoice" "1.0.1"
                "08h4jsrd2j5k6lp1b9v5p1f1g7cmyzm4djsvb3ydywdb4hmqashb"))

(define rust-core-foundation-sys-0.8.3
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "core-foundation-sys" "0.8.3"
                "1p5r2wckarkpkyc4z83q08dwpvcafrb1h6fxfa3qnikh8szww9sq"))

(define rust-core-foundation-sys-0.8.6
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "core-foundation-sys" "0.8.6"
                "13w6sdf06r0hn7bx2b45zxsg1mm2phz34jikm6xc5qrbr6djpsh6"))

(define rust-cpufeatures-0.2.12
  (crate-source "cpufeatures" "0.2.12"
                "012m7rrak4girqlii3jnqwrr73gv1i980q4wra5yyyhvzwk5xzjk"))

(define rust-cpufeatures-0.2.5
  (crate-source "cpufeatures" "0.2.5"
                "08535izlz4kx8z1kkcp0gy80gqk7k19dqiiysj6r5994bsyrgn98"))

(define rust-crossbeam-channel-0.5.13
  (crate-source "crossbeam-channel" "0.5.13"
                "1wkx45r34v7g3wyi3lg2wz536lrrrab4h4hh741shfhr8rlhsj1k"))

(define rust-crossbeam-channel-0.5.7
  (crate-source "crossbeam-channel" "0.5.7"
                "130j2k6872gqim4as8g6hfhsp7xmzjx09vwi9i8lcx3rg223wayg"))

(define rust-crossbeam-deque-0.8.5
  (crate-source "crossbeam-deque" "0.8.5"
                "03bp38ljx4wj6vvy4fbhx41q8f585zyqix6pncz1mkz93z08qgv1"))

(define rust-crossbeam-epoch-0.9.18
  (crate-source "crossbeam-epoch" "0.9.18"
                "03j2np8llwf376m3fxqx859mgp9f83hj1w34153c7a9c7i5ar0jv"))

(define rust-crossbeam-utils-0.8.15
  (crate-source "crossbeam-utils" "0.8.15"
                "0jwq8srmjcwvq9q883k9zyb26qqznaj4jjqdxmvw7xcmrkc3q1iw"))

(define rust-crossbeam-utils-0.8.20
  (crate-source "crossbeam-utils" "0.8.20"
                "100fksq5mm1n7zj242cclkw6yf7a4a8ix3lvpfkhxvdhbda9kv12"))

(define rust-crypto-common-0.1.6
  (crate-source "crypto-common" "0.1.6"
                "1cvby95a6xg7kxdz5ln3rl9xh66nz66w46mm3g56ri1z5x815yqv"))

(define rust-cxx-1.0.93
  (crate-source "cxx" "1.0.93"
                "0f6hfgga22v5fhcy1wywkmjy6bn1y7ay9xyxcn1h2haw6cch9h59"))

(define rust-cxx-build-1.0.93
  (crate-source "cxx-build" "1.0.93"
                "1jnljambiah2frg97bivgds5fciy2g7mwm686gqgz61s86nhg0zv"))

(define rust-cxxbridge-flags-1.0.93
  (crate-source "cxxbridge-flags" "1.0.93"
                "0ccxpl7wnvlv4synsr3sd46z112k1dgxaabdb49cn5c9n0p2xigd"))

(define rust-cxxbridge-macro-1.0.93
  (crate-source "cxxbridge-macro" "1.0.93"
                "0pqwvgy0ajw7crsbxhvvvyv3lqj282a3yws1qbk5938dbl0nj5b3"))

(define rust-data-encoding-2.6.0
  (crate-source "data-encoding" "2.6.0"
                "1qnn68n4vragxaxlkqcb1r28d3hhj43wch67lm4rpxlw89wnjmp8"))

(define rust-dbus-0.9.7
  (crate-source "dbus" "0.9.7"
                "06vdv4aarjs4w6byg9nqajr67c8qvlhk3153ic2i65pvp63ikchv"))

(define rust-digest-0.10.6
  (crate-source "digest" "0.10.6"
                "0vz74785s96g727vg37iwkjvbkcfzp093j49ihhyf8sh9s7kfs41"))

(define rust-digest-0.10.7
  (crate-source "digest" "0.10.7"
                "14p2n6ih29x81akj097lvz7wi9b6b9hvls0lwrv7b6xwyy0s5ncy"))

(define rust-elasticlunr-rs-3.0.2
  (crate-source "elasticlunr-rs" "3.0.2"
                "0wb5kypd4pi3672zwq38vq1rynwwvs16dvjg47x6sr80lmikis21"))

(define rust-env-filter-0.1.0
  (crate-source "env_filter" "0.1.0"
                "1spp4jx0fissi0bg00d8nn4vnjwf6y3hr7d0vmcq65gb214al2d0"))

(define rust-env-logger-0.10.0
  (crate-source "env_logger" "0.10.0"
                "1w797qgkrmqdacsbc0j6yvpnmvfc9lx6k8fm79rndkxci5mapkc5"))

(define rust-env-logger-0.11.3
  (crate-source "env_logger" "0.11.3"
                "1fa34dr082zfih5pw821d13kr6lcg18x6z08pa09d0aip8wmicrq"))

(define rust-equivalent-1.0.1
  (crate-source "equivalent" "1.0.1"
                "1malmx5f4lkfvqasz319lq6gb3ddg19yzf9s8cykfsgzdmyq0hsl"))

(define rust-errno-0.2.8
  (crate-source "errno" "0.2.8"
                "18cnqgk8r6lq1n5cfy3bryiyz9zkqr10dxj49sa3fkzfamih8fgn"))

(define rust-errno-0.3.9
  (crate-source "errno" "0.3.9"
                "1fi0m0493maq1jygcf1bya9cymz2pc1mqxj26bdv7yjd37v5qk2k"))

(define rust-errno-dragonfly-0.1.2
  (crate-source "errno-dragonfly" "0.1.2"
                "1grrmcm6q8512hkq5yzch3yv8wafflc2apbmsaabiyk44yqz2s5a"))

(define rust-fastrand-1.9.0
  (crate-source "fastrand" "1.9.0"
                "1gh12m56265ihdbzh46bhh0jf74i197wm51jg1cw75q7ggi96475"))

(define rust-fastrand-2.1.0
  (crate-source "fastrand" "2.1.0"
                "06p5d0rxq7by260m4ym9ial0bwgi0v42lrvhl6nm2g7h0h2m3h4z"))

(define rust-filetime-0.2.20
  (crate-source "filetime" "0.2.20"
                "04k4imip9hjm56pirnmjz1h7sn80124nz4bdvjggy8hvs7lfcgca"))

(define rust-filetime-0.2.23
  (crate-source "filetime" "0.2.23"
                "1za0sbq7fqidk8aaq9v7m9ms0sv8mmi49g6p5cphpan819q4gr0y"))

(define rust-fnv-1.0.7
  (crate-source "fnv" "1.0.7"
                "1hc2mcqha06aibcaza94vbi81j6pr9a1bbxrxjfhc91zin8yr7iz"))

(define rust-form-urlencoded-1.1.0
  (crate-source "form_urlencoded" "1.1.0"
                "1y3bwavygjzv7b0yqsjqk33yi6wz25b7q2aaq9h54vqmc7qq9hx9"))

(define rust-form-urlencoded-1.2.1
  (crate-source "form_urlencoded" "1.2.1"
                "0milh8x7nl4f450s3ddhg57a3flcv6yq8hlkyk6fyr3mcb128dp1"))

(define rust-fsevent-sys-4.1.0
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "fsevent-sys" "4.1.0"
                "1liz67v8b0gcs8r31vxkvm2jzgl9p14i78yfqx81c8sdv817mvkn"))

(define rust-futf-0.1.5
  (crate-source "futf" "0.1.5"
                "0hvqk2r7v4fnc34hvc3vkri89gn52d5m9ihygmwn75l1hhp0whnz"))

(define rust-futures-channel-0.3.27
  (crate-source "futures-channel" "0.3.27"
                "1b7p7jb1bbwddqs3k4vg70jq1hdb7i1knzgdn6sfghywl2ji6iqn"))

(define rust-futures-channel-0.3.30
  (crate-source "futures-channel" "0.3.30"
                "0y6b7xxqdjm9hlcjpakcg41qfl7lihf6gavk8fyqijsxhvbzgj7a"))

(define rust-futures-core-0.3.27
  (crate-source "futures-core" "0.3.27"
                "1pb9vsvh6xnv0xpzj73g6wl1357nzacyxq0x96n3sdknmb0s1mw6"))

(define rust-futures-core-0.3.30
  (crate-source "futures-core" "0.3.30"
                "07aslayrn3lbggj54kci0ishmd1pr367fp7iks7adia1p05miinz"))

(define rust-futures-macro-0.3.27
  (crate-source "futures-macro" "0.3.27"
                "1dk3m7jpbj9qkxcwmqxnan1pli23hhcjqzwpp2wdh6v36zclxc9y"))

(define rust-futures-macro-0.3.30
  (crate-source "futures-macro" "0.3.30"
                "1b49qh9d402y8nka4q6wvvj0c88qq91wbr192mdn5h54nzs0qxc7"))

(define rust-futures-sink-0.3.27
  (crate-source "futures-sink" "0.3.27"
                "1wnjp3h90mm6qfq59fy26ayrvbncy3hrsp481alb5bzc98x0i4zc"))

(define rust-futures-sink-0.3.30
  (crate-source "futures-sink" "0.3.30"
                "1dag8xyyaya8n8mh8smx7x6w2dpmafg2din145v973a3hw7f1f4z"))

(define rust-futures-task-0.3.27
  (crate-source "futures-task" "0.3.27"
                "0y98b6mkb3svh0zvs1axmka11bgfd8pc2f0459a1cyxk6c6m8rgx"))

(define rust-futures-task-0.3.30
  (crate-source "futures-task" "0.3.30"
                "013h1724454hj8qczp8vvs10qfiqrxr937qsrv6rhii68ahlzn1q"))

(define rust-futures-util-0.3.27
  (crate-source "futures-util" "0.3.27"
                "1aw45s2adi1asd6827ya6n4i43wps4wqzv8z462yq0qm91zb3xiy"))

(define rust-futures-util-0.3.30
  (crate-source "futures-util" "0.3.30"
                "0j0xqhcir1zf2dcbpd421kgw6wvsk0rpxflylcysn1rlp3g02r1x"))

(define rust-generic-array-0.14.6
  (crate-source "generic-array" "0.14.6"
                "1fgi07v268jd0mr6xc42rjbq0wzl8ngsgp5b8wj33wwpfaa9xx5z"))

(define rust-generic-array-0.14.7
  (crate-source "generic-array" "0.14.7"
                "16lyyrzrljfq424c3n8kfwkqihlimmsg5nhshbbp48np3yjrqr45"))

(define rust-getopts-0.2.21
  (crate-source "getopts" "0.2.21"
                "1mgb3qvivi26gs6ihqqhh8iyhp3vgxri6vwyrwg28w0xqzavznql"))

(define rust-getrandom-0.2.15
  (crate-source "getrandom" "0.2.15"
                "1mzlnrb3dgyd1fb84gvw10pyr8wdqdl4ry4sr64i1s8an66pqmn4"))

(define rust-getrandom-0.2.8
  (crate-source "getrandom" "0.2.8"
                "0cbb766pcyi7sws0fnp1pxkz0nhiya0ckallq502bxmq49mfnnn0"))

(define rust-gimli-0.29.0
  (crate-source "gimli" "0.29.0"
                "1zgzprnjaawmg6zyic4f2q2hc39kdhn116qnkqpgvsasgc3x9v20"))

(define rust-gitignore-1.0.7
  (crate-source "gitignore" "1.0.7"
                "197rlas99iqc95fhikyspfa5flhva9pbl1jc8fn9h50ccbj91akq"))

(define rust-glob-0.3.1
  (crate-source "glob" "0.3.1"
                "16zca52nglanv23q5qrwd5jinw3d3as5ylya6y1pbx47vkxvrynj"))

(define rust-globset-0.4.14
  (crate-source "globset" "0.4.14"
                "1qab0c1drpybgm4nc92lf8b46x0ap44c9y4k23rndgc5bfdkpnjp"))

(define rust-h2-0.3.16
  (crate-source "h2" "0.3.16"
                "0kcjammvjdmxnqh8fljidirxpcdsna75vgv6yljgd0dmi52vbrsv"))

(define rust-h2-0.3.26
  (crate-source "h2" "0.3.26"
                "1s7msnfv7xprzs6xzfj5sg6p8bjcdpcqcmjjbkd345cyi1x55zl1"))

(define rust-handlebars-4.3.6
  (crate-source "handlebars" "4.3.6"
                "0fpfdm56sn1dnsghkrjirpvrmg4csdy7nm3jg8s2qgvi0dfzjph3"))

(define rust-handlebars-5.1.2
  (crate-source "handlebars" "5.1.2"
                "16skfw1kzkn188zv6plhrmiw1mjayy6d9f6iwklr6qqfdawqb16h"))

(define rust-hashbrown-0.12.3
  (crate-source "hashbrown" "0.12.3"
                "1268ka4750pyg2pbgsr43f0289l5zah4arir2k4igx5a8c6fg7la"))

(define rust-hashbrown-0.14.5
  (crate-source "hashbrown" "0.14.5"
                "1wa1vy1xs3mp11bn3z9dv0jricgr6a2j0zkf1g19yz3vw4il89z5"))

(define rust-headers-0.3.8
  (crate-source "headers" "0.3.8"
                "11258p6q2md68sfhmqrgrx23vjiapqcbxffh1hz223awivdp5qzk"))

(define rust-headers-0.3.9
  (crate-source "headers" "0.3.9"
                "0w62gnwh2p1lml0zqdkrx9dp438881nhz32zrzdy61qa0a9kns06"))

(define rust-headers-core-0.2.0
  (crate-source "headers-core" "0.2.0"
                "0ab469xfpd411mc3dhmjhmzrhqikzyj8a17jn5bkj9zfpy0n9xp7"))

(define rust-hermit-abi-0.1.19
  (crate-source "hermit-abi" "0.1.19"
                "0cxcm8093nf5fyn114w8vxbrbcyvv91d4015rdnlgfll7cs6gd32"))

(define rust-hermit-abi-0.2.6
  (crate-source "hermit-abi" "0.2.6"
                "1iz439yz9qzk3rh9pqx2rz5c4107v3qbd7bppfsbzb1mzr02clgf"))

(define rust-hermit-abi-0.3.1
  (crate-source "hermit-abi" "0.3.1"
                "11j2v3q58kmi5mhjvh6hfrb7il2yzg7gmdf5lpwnwwv6qj04im7y"))

(define rust-hermit-abi-0.3.9
  (crate-source "hermit-abi" "0.3.9"
                "092hxjbjnq5fmz66grd9plxd0sh6ssg5fhgwwwqbrzgzkjwdycfj"))

(define rust-html5ever-0.26.0
  (crate-source "html5ever" "0.26.0"
                "1dx3lhfwngi21wa79cpjv5rd4wn5vmklr50wrwbryidq92mqr9my"))

(define rust-html5ever-0.27.0
  (crate-source "html5ever" "0.27.0"
                "1m24sbpk572f5qhhkj4kkxvsd64rn968s0vxwvqlds76w2pp2dy1"))

(define rust-http-0.2.12
  (crate-source "http" "0.2.12"
                "1w81s4bcbmcj9bjp7mllm8jlz6b31wzvirz8bgpzbqkpwmbvn730"))

(define rust-http-0.2.9
  (crate-source "http" "0.2.9"
                "10j4jjpngaymxjvi92hllr2y6acr09pq61cvzxd44qzvkb4zyvmx"))

(define rust-http-1.1.0
  (crate-source "http" "1.1.0"
                "0n426lmcxas6h75c2cp25m933pswlrfjz10v91vc62vib2sdvf91"))

(define rust-http-body-0.4.5
  (crate-source "http-body" "0.4.5"
                "1l967qwwlvhp198xdrnc0p5d7jwfcp6q2lm510j6zqw4s4b8zwym"))

(define rust-http-body-0.4.6
  (crate-source "http-body" "0.4.6"
                "1lmyjfk6bqk6k9gkn1dxq770sb78pqbqshga241hr5p995bb5skw"))

(define rust-httparse-1.8.0
  (crate-source "httparse" "1.8.0"
                "010rrfahm1jss3p022fqf3j3jmm72vhn4iqhykahb9ynpaag75yq"))

(define rust-httparse-1.9.4
  (crate-source "httparse" "1.9.4"
                "1nc2s1pziq5ncl39xm7ybdhpnw5xsm505smqirr0py2v2550pk0g"))

(define rust-httpdate-1.0.2
  (crate-source "httpdate" "1.0.2"
                "08bln7b1ibdw26gl8h4dr6rlybvlkyhlha309xbh9ghxh9nf78f4"))

(define rust-httpdate-1.0.3
  (crate-source "httpdate" "1.0.3"
                "1aa9rd2sac0zhjqh24c9xvir96g188zldkx0hr6dnnlx5904cfyz"))

(define rust-humantime-2.1.0
  (crate-source "humantime" "2.1.0"
                "1r55pfkkf5v0ji1x6izrjwdq9v6sc7bv99xj6srywcar37xmnfls"))

(define rust-hyper-0.14.25
  (crate-source "hyper" "0.14.25"
                "16cqihimhv50gq1nz5dw71icxmbwsws8fzfmzw4j70hryr7mapnc"))

(define rust-hyper-0.14.30
  (crate-source "hyper" "0.14.30"
                "1jayxag79yln1nzyzx652kcy1bikgwssn6c4zrrp5v7s3pbdslm1"))

(define rust-iana-time-zone-0.1.54
  (crate-source "iana-time-zone" "0.1.54"
                "0v9yhwp0g5mbzf4k3k2d8x11q2ghwxci3hamy39gi6bfg1vcq5qc"))

(define rust-iana-time-zone-0.1.60
  (crate-source "iana-time-zone" "0.1.60"
                "0hdid5xz3jznm04lysjm3vi93h3c523w0hcc3xba47jl3ddbpzz7"))

(define rust-iana-time-zone-haiku-0.1.1
  (crate-source "iana-time-zone-haiku" "0.1.1"
                "1jix9qrqxclj9r4wkg7d3fr987d77vdg3qy2c5hl4ry19wlaw0q7"))

(define rust-iana-time-zone-haiku-0.1.2
  (crate-source "iana-time-zone-haiku" "0.1.2"
                "17r6jmj31chn7xs9698r122mapq85mfnv98bb4pg6spm0si2f67k"))

(define rust-idna-0.3.0
  (crate-source "idna" "0.3.0"
                "1rh9f9jls0jy3g8rh2bfpjhvvhh4q80348jc4jr2s844133xykg1"))

(define rust-idna-0.5.0
  (crate-source "idna" "0.5.0"
                "1xhjrcjqq0l5bpzvdgylvpkgk94panxgsirzhjnnqfdgc4a9nkb3"))

(define rust-ignore-0.4.22
  (crate-source "ignore" "0.4.22"
                "1wcaqpi6djqgi1brghrdyw4d5qgnwzhqrqyn4mar4vp677gi0s5l"))

(define rust-indexmap-1.9.2
  (crate-source "indexmap" "1.9.2"
                "16dkr2h5p379jcr8rnb420396yvzid2myirc2w70zcf43yffg18q"))

(define rust-indexmap-2.2.6
  (crate-source "indexmap" "2.2.6"
                "09hgwi2ig0wyj5rjziia76zmhgfj95k0jb4ic3iiawm4vlavg3qn"))

(define rust-inotify-0.9.6
  (crate-source "inotify" "0.9.6"
                "1zxb04c4qccp8wnr3v04l503qpxzxzzzph61amlqbsslq4z9s1pq"))

(define rust-inotify-sys-0.1.5
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "inotify-sys" "0.1.5"
                "1syhjgvkram88my04kv03s0zwa66mdwa5v7ddja3pzwvx2sh4p70"))

(define rust-instant-0.1.12
  (crate-source "instant" "0.1.12"
                "0b2bx5qdlwayriidhrag8vhy10kdfimfhmb3jnjmsz2h9j1bwnvs"))

(define rust-io-lifetimes-1.0.9
  (crate-source "io-lifetimes" "1.0.9"
                "1sqa81fm172q7gnd3q2v7l3a6fb2ymz6q96j9rhvq48izba0y9q9"))

(define rust-is-terminal-0.4.5
  (crate-source "is-terminal" "0.4.5"
                "17n6j3pa0qisdpg4k9b0dfm71gx189pb376h834rr5vy8lcwi1w6"))

(define rust-is-terminal-polyfill-1.70.0
  (crate-source "is_terminal_polyfill" "1.70.0"
                "0018q5cf3rifbnzfc1w1z1xcx9c6i7xlywp2n0fw4limq1vqaizq"))

(define rust-itoa-1.0.11
  (crate-source "itoa" "1.0.11"
                "0nv9cqjwzr3q58qz84dcz63ggc54yhf1yqar1m858m1kfd4g3wa9"))

(define rust-itoa-1.0.6
  (crate-source "itoa" "1.0.6"
                "19jc2sa3wvdc29zhgbwf3bayikq4rq18n20dbyg9ahd4hbsxjfj5"))

(define rust-js-sys-0.3.61
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "js-sys" "0.3.61"
                "0c075apyc5fxp2sbgr87qcvq53pcjxmp05l47lzlhpn5a0hxwpa4"))

(define rust-js-sys-0.3.69
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "js-sys" "0.3.69"
                "0v99rz97asnzapb0jsc3jjhvxpfxr7h7qd97yqyrf9i7viimbh99"))

(define rust-kqueue-1.0.7
  (crate-source "kqueue" "1.0.7"
                "165dvjbf7s0nv6q8r9zkzi1v0g81c65a81wqm9bi5xavl45wd3rc"))

(define rust-kqueue-1.0.8
  (crate-source "kqueue" "1.0.8"
                "033x2knkbv8d3jy6i9r32jcgsq6zm3g97zh5la43amkv3g5g2ivl"))

(define rust-kqueue-sys-1.0.3
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "kqueue-sys" "1.0.3"
                "11z5labbms9vn9m6csi5383dmrlmdgsxq13ls9fwa6zhi5a5hrw3"))

(define rust-kqueue-sys-1.0.4
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "kqueue-sys" "1.0.4"
                "12w3wi90y4kwis4k9g6fp0kqjdmc6l00j16g8mgbhac7vbzjb5pd"))

(define rust-lazy-static-1.4.0
  (crate-source "lazy_static" "1.4.0"
                "0in6ikhw8mgl33wjv6q6xfrb5b9jr16q8ygjy803fay4zcisvaz2"))

(define rust-libc-0.2.140
  (crate-source "libc" "0.2.140"
                "037qjmhfv8iyzfv6zqapxxvf6p1ydg6dzgzhkjbimbhzj8s768lr"))

(define rust-libc-0.2.155
  (crate-source "libc" "0.2.155"
                "0z44c53z54znna8n322k5iwg80arxxpdzjj5260pxxzc9a58icwp"))

(define rust-libdbus-sys-0.2.5
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "libdbus-sys" "0.2.5"
                "0wjw93q6ckrn8qdrxzdi02f0ma9g7nnlpgkrkcll1mjhnw95a206"))

(define rust-link-cplusplus-1.0.8
  (crate-source "link-cplusplus" "1.0.8"
                "1x84vvg7gn94x9zrvd67602h3ricmhlv19cpl2alzhqkqz4hglpc"))

(define rust-linux-raw-sys-0.1.4
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "linux-raw-sys" "0.1.4"
                "1926520si5wkn4m6iz6ka97ya5q1dgr8ib3fd705fscfgixgflgh"))

(define rust-linux-raw-sys-0.4.14
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "linux-raw-sys" "0.4.14"
                "12gsjgbhhjwywpqcrizv80vrp7p7grsz5laqq773i33wphjsxcvq"))

(define rust-lock-api-0.4.12
  (crate-source "lock_api" "0.4.12"
                "05qvxa6g27yyva25a5ghsg85apdxkvr77yhkyhapj6r8vnf8pbq7"))

(define rust-lock-api-0.4.9
  (crate-source "lock_api" "0.4.9"
                "1py41vk243hwk345nhkn5nw0bd4m03gzjmprdjqq6rg5dwv12l23"))

(define rust-log-0.4.17
  (crate-source "log" "0.4.17"
                "0biqlaaw1lsr8bpnmbcc0fvgjj34yy79ghqzyi0ali7vgil2xcdb"))

(define rust-log-0.4.22
  (crate-source "log" "0.4.22"
                "093vs0wkm1rgyykk7fjbqp2lwizbixac1w52gv109p5r4jh0p9x7"))

(define rust-mac-0.1.1
  (crate-source "mac" "0.1.1"
                "194vc7vrshqff72rl56f9xgb0cazyl4jda7qsv31m5l6xx7hq7n4"))

(define rust-maplit-1.0.2
  (crate-source "maplit" "1.0.2"
                "07b5kjnhrrmfhgqm9wprjw8adx6i225lqp49gasgqg74lahnabiy"))

(define rust-markup5ever-0.11.0
  (crate-source "markup5ever" "0.11.0"
                "05mhzsp6lfxla1fgd0ac283b405s6kyj27wj5r6d7wq42jxjj9ks"))

(define rust-markup5ever-0.12.1
  (crate-source "markup5ever" "0.12.1"
                "0idy4vjihg2dw73j2vkb5kdghvga3bwnw0qx8jwci4m6xfxkmkhn"))

(define rust-mdbook-0.4.28
  (crate-source "mdbook" "0.4.28"
                "18017zfr54spwam4dy6gs27la1hszyfigsv6np0qp1jz5vycnkbn"))

(define rust-mdbook-0.4.40
  (crate-source "mdbook" "0.4.40"
                "19gfj4j1h4md0756g8mmwmjj6gddaw0jp2bwy072406jkghkhnml"))

(define rust-memchr-2.5.0
  (crate-source "memchr" "2.5.0"
                "0vanfk5mzs1g1syqnj03q8n0syggnhn55dq535h2wxr7rwpfbzrd"))

(define rust-memchr-2.7.4
  (crate-source "memchr" "2.7.4"
                "18z32bhxrax0fnjikv475z7ii718hq457qwmaryixfxsl2qrmjkq"))

(define rust-mime-0.3.17
  (crate-source "mime" "0.3.17"
                "16hkibgvb9klh0w0jk5crr5xv90l3wlf77ggymzjmvl1818vnxv8"))

(define rust-mime-guess-2.0.4
  (crate-source "mime_guess" "2.0.4"
                "1vs28rxnbfwil6f48hh58lfcx90klcvg68gxdc60spwa4cy2d4j1"))

(define rust-mime-guess-2.0.5
  (crate-source "mime_guess" "2.0.5"
                "03jmg3yx6j39mg0kayf7w4a886dl3j15y8zs119zw01ccy74zi7p"))

(define rust-miniz-oxide-0.7.4
  (crate-source "miniz_oxide" "0.7.4"
                "024wv14aa75cvik7005s5y2nfc8zfidddbd7g55g7sjgnzfl18mq"))

(define rust-mio-0.8.11
  (crate-source "mio" "0.8.11"
                "034byyl0ardml5yliy1hmvx8arkmn9rv479pid794sm07ia519m4"))

(define rust-mio-0.8.6
  (crate-source "mio" "0.8.6"
                "1ygx5chq81k3vk2bx722xwcwf2qydmm337jsnijgzd7mxx39m7av"))

(define rust-new-debug-unreachable-1.0.4
  (crate-source "new_debug_unreachable" "1.0.4"
                "0m1bg3wz3nvxdryg78x4i8hh9fys4wp2bi0zg821dhvf44v4g8p4"))

(define rust-new-debug-unreachable-1.0.6
  (crate-source "new_debug_unreachable" "1.0.6"
                "11phpf1mjxq6khk91yzcbd3ympm78m3ivl7xg6lg2c0lf66fy3k5"))

(define rust-normpath-1.2.0
  (crate-source "normpath" "1.2.0"
                "01184z83w3i57crmmi1fqwhlvp2xza143mvp9gbzxwknjhm9acaq"))

(define rust-notify-5.1.0
  (crate-source "notify" "5.1.0"
                "1a8vxbyh3aghyyvg76x4zzdwhr0d9p20x706vf7y81lalq58bsjq"))

(define rust-notify-6.1.1
  (crate-source "notify" "6.1.1"
                "0bad98r0ilkhhq2jg3zs11zcqasgbvxia8224wpasm74n65vs1b2"))

(define rust-notify-debouncer-mini-0.2.1
  (crate-source "notify-debouncer-mini" "0.2.1"
                "0yq0r7dzfy81drs71g47d6z8gpjpcjn907xn3qy18jq99yi9ygp2"))

(define rust-notify-debouncer-mini-0.4.1
  (crate-source "notify-debouncer-mini" "0.4.1"
                "0hwxdbzyx01pzwyld1dk7sc7ak5k3xkjz2l59ppwa7rajwhv4h2x"))

(define rust-num-cpus-1.15.0
  (crate-source "num_cpus" "1.15.0"
                "0fsrjy3arnbcl41vz0gppya8d7d24cpkjgfflr3v8pivl4nrxb0g"))

(define rust-num-cpus-1.16.0
  (crate-source "num_cpus" "1.16.0"
                "0hra6ihpnh06dvfvz9ipscys0xfqa9ca9hzp384d5m02ssvgqqa1"))

(define rust-num-integer-0.1.45
  (crate-source "num-integer" "0.1.45"
                "1ncwavvwdmsqzxnn65phv6c6nn72pnv9xhpmjd6a429mzf4k6p92"))

(define rust-num-traits-0.2.15
  (crate-source "num-traits" "0.2.15"
                "1kfdqqw2ndz0wx2j75v9nbjx7d3mh3150zs4p5595y02rwsdx3jp"))

(define rust-num-traits-0.2.19
  (crate-source "num-traits" "0.2.19"
                "0h984rhdkkqd4ny9cif7y2azl3xdfb7768hb9irhpsch4q3gq787"))

(define rust-object-0.36.1
  (crate-source "object" "0.36.1"
                "1kng5iqp4az48kn2vfd1irv12yp0yvj25agizlcgrpan3mnq86q8"))

(define rust-once-cell-1.17.1
  (crate-source "once_cell" "1.17.1"
                "1lrsy9c5ikf2iwxr4iwgd3rlq9mg8alh0np1g8abnvp1k4151rdp"))

(define rust-once-cell-1.19.0
  (crate-source "once_cell" "1.19.0"
                "14kvw7px5z96dk4dwdm1r9cqhhy2cyj1l5n5b29mynbb8yr15nrz"))

(define rust-opener-0.5.2
  (crate-source "opener" "0.5.2"
                "01ghahdn64lw4whj0p70vmzivrdlmca2629gplalq99pirkiag19"))

(define rust-opener-0.7.1
  (crate-source "opener" "0.7.1"
                "1h4h79ggp6jgd3p5ivnzhb75c73jj8xivx5gzzlzn41jcnz39pzq"))

(define rust-os-str-bytes-6.5.0
  (crate-source "os_str_bytes" "6.5.0"
                "0rz2711gl575ng6vm9a97q42wqnf4wk1165wn221jb8gn17z9vff"))

(define rust-parking-lot-0.12.1
  (crate-source "parking_lot" "0.12.1"
                "13r2xk7mnxfc5g0g6dkdxqdqad99j7s7z8zhzz4npw5r0g0v4hip"))

(define rust-parking-lot-0.12.3
  (crate-source "parking_lot" "0.12.3"
                "09ws9g6245iiq8z975h8ycf818a66q3c6zv4b5h8skpm7hc1igzi"))

(define rust-parking-lot-core-0.9.10
  (crate-source "parking_lot_core" "0.9.10"
                "1y3cf9ld9ijf7i4igwzffcn0xl16dxyn4c5bwgjck1dkgabiyh0y"))

(define rust-parking-lot-core-0.9.7
  (crate-source "parking_lot_core" "0.9.7"
                "08cm5gg3a4jmr683x9dgih8vj66yn772kjvc8y1m0flyz6wwnsch"))

(define rust-pathdiff-0.2.1
  (crate-source "pathdiff" "0.2.1"
                "1pa4dcmb7lwir4himg1mnl97a05b2z0svczg62l8940pbim12dc8"))

(define rust-percent-encoding-2.2.0
  (crate-source "percent-encoding" "2.2.0"
                "13nrpp6r1f4k14viksga3094krcrxgv4b42kqbriy63k7ln5g327"))

(define rust-percent-encoding-2.3.1
  (crate-source "percent-encoding" "2.3.1"
                "0gi8wgx0dcy8rnv1kywdv98lwcx67hz0a0zwpib5v2i08r88y573"))

(define rust-pest-2.5.6
  (crate-source "pest" "2.5.6"
                "1xr2ny6dbapkiyh8qx0ysnsyx2n6ms41gmckqcmxg5af4fdr7gcc"))

(define rust-pest-2.7.11
  (crate-source "pest" "2.7.11"
                "15cxh3nc7yibzjn6dbndjkbhadhkry60jdx83kf5ywr67zwdylyd"))

(define rust-pest-derive-2.5.6
  (crate-source "pest_derive" "2.5.6"
                "1mq7yzjrb9xxkzdi66fp9jqm106xg0h8zghm10s2f2ix7y38c4d8"))

(define rust-pest-derive-2.7.11
  (crate-source "pest_derive" "2.7.11"
                "16p49072arqm45l6j5blisjshj45rxpx6m254hf3nxx6xhmqsm1a"))

(define rust-pest-generator-2.5.6
  (crate-source "pest_generator" "2.5.6"
                "0svrhdv5cnakzkj7mmzlmwik5p5k4qpb7b25qddc34ripwhfz8bm"))

(define rust-pest-generator-2.7.11
  (crate-source "pest_generator" "2.7.11"
                "10vi0wbrxih85pghd1y2vkpnka68hyl5wkplpbf2amqlilpai4rw"))

(define rust-pest-meta-2.5.6
  (crate-source "pest_meta" "2.5.6"
                "106cq75hh316lx91n4r1q8vp338vlmczy2n9xg2hv8hk3x5jhfsy"))

(define rust-pest-meta-2.7.11
  (crate-source "pest_meta" "2.7.11"
                "0ksc295cyz9yxzsqvaaxfmmwrapzns2nfksyqbgbw23yxagl4hd9"))

(define rust-phf-0.10.1
  (crate-source "phf" "0.10.1"
                "0naj8n5nasv5hj5ldlva3cl6y3sv7zp3kfgqylhbrg55v3mg3fzs"))

(define rust-phf-0.11.2
  (crate-source "phf" "0.11.2"
                "1p03rsw66l7naqhpgr1a34r9yzi1gv9jh16g3fsk6wrwyfwdiqmd"))

(define rust-phf-codegen-0.10.0
  (crate-source "phf_codegen" "0.10.0"
                "1k8kdad9wk2d5972k6jmjki2xpdy2ky4zd19rv7ybm2dpjlc7cag"))

(define rust-phf-codegen-0.11.2
  (crate-source "phf_codegen" "0.11.2"
                "0nia6h4qfwaypvfch3pnq1nd2qj64dif4a6kai3b7rjrsf49dlz8"))

(define rust-phf-generator-0.10.0
  (crate-source "phf_generator" "0.10.0"
                "1mlq6hlajsvlsx6rhw49g9ricsm017lrxmgmmbk85sxm7f4qaljx"))

(define rust-phf-generator-0.11.2
  (crate-source "phf_generator" "0.11.2"
                "1c14pjyxbcpwkdgw109f7581cc5fa3fnkzdq1ikvx7mdq9jcrr28"))

(define rust-phf-shared-0.10.0
  (crate-source "phf_shared" "0.10.0"
                "15n02nc8yqpd8hbxngblar2g53p3nllc93d8s8ih3p5cf7bnlydn"))

(define rust-phf-shared-0.11.2
  (crate-source "phf_shared" "0.11.2"
                "0azphb0a330ypqx3qvyffal5saqnks0xvl8rj73jlk3qxxgbkz4h"))

(define rust-pin-project-1.0.12
  (crate-source "pin-project" "1.0.12"
                "1k3f9jkia3idxl2pqxamszwnl89dk52fa4jqj3p7zmmwnq4scadd"))

(define rust-pin-project-1.1.5
  (crate-source "pin-project" "1.1.5"
                "1cxl146x0q7lawp0m1826wsgj8mmmfs6ja8q7m6f7ff5j6vl7gxn"))

(define rust-pin-project-internal-1.0.12
  (crate-source "pin-project-internal" "1.0.12"
                "0maa6icn7rdfy4xvgfaq7m7bwpw9f19wg76f1ncsiixd0lgdp6q6"))

(define rust-pin-project-internal-1.1.5
  (crate-source "pin-project-internal" "1.1.5"
                "0r9r4ivwiyqf45sv6b30l1dx282lxaax2f6gl84jwa3q590s8f1g"))

(define rust-pin-project-lite-0.2.14
  (crate-source "pin-project-lite" "0.2.14"
                "00nx3f04agwjlsmd3mc5rx5haibj2v8q9b52b0kwn63wcv4nz9mx"))

(define rust-pin-project-lite-0.2.9
  (crate-source "pin-project-lite" "0.2.9"
                "05n1z851l356hpgqadw4ar64mjanaxq1qlwqsf2k05ziq8xax9z0"))

(define rust-pin-utils-0.1.0
  (crate-source "pin-utils" "0.1.0"
                "117ir7vslsl2z1a7qzhws4pd01cg2d3338c47swjyvqv2n60v1wb"))

(define rust-pkg-config-0.3.30
  (crate-source "pkg-config" "0.3.30"
                "1v07557dj1sa0aly9c90wsygc0i8xv5vnmyv0g94lpkvj8qb4cfj"))

(define rust-ppv-lite86-0.2.17
  (crate-source "ppv-lite86" "0.2.17"
                "1pp6g52aw970adv3x2310n7glqnji96z0a9wiamzw89ibf0ayh2v"))

(define rust-precomputed-hash-0.1.1
  (crate-source "precomputed-hash" "0.1.1"
                "075k9bfy39jhs53cb2fpb9klfakx2glxnf28zdw08ws6lgpq6lwj"))

(define rust-proc-macro2-1.0.53
  (crate-source "proc-macro2" "1.0.53"
                "0wwvd6s093q3xc1lvzrc4j40z1h4rkjq8m01mygw0fc2qwwnhims"))

(define rust-proc-macro2-1.0.86
  (crate-source "proc-macro2" "1.0.86"
                "0xrv22p8lqlfdf1w0pj4si8n2ws4aw0kilmziwf0vpv5ys6rwway"))

(define rust-pulldown-cmark-0.10.3
  (crate-source "pulldown-cmark" "0.10.3"
                "14rrzqnv6j64j75558m7gzw6lc9b24057v6415smx1z7cvm9p5vn"))

(define rust-pulldown-cmark-0.11.0
  (crate-source "pulldown-cmark" "0.11.0"
                "1h5fcmbn2f1dhg7iqm4cwyzhscc5aavsj815bjnyb76k26gp6il7"))

(define rust-pulldown-cmark-0.9.2
  (crate-source "pulldown-cmark" "0.9.2"
                "0qzd01nqrh0nhfl06brbrnavmp6izj7riznbnmbq2xkqphscd71d"))

(define rust-pulldown-cmark-escape-0.10.1
  (crate-source "pulldown-cmark-escape" "0.10.1"
                "1lqx7c2f0bx0qq9kkyn18gsa2dl2sk8x5jp8gvdax75w73sqyd5x"))

(define rust-pulldown-cmark-escape-0.11.0
  (crate-source "pulldown-cmark-escape" "0.11.0"
                "1bp13akkz52p43vh2ffpgv604l3xd9b67b4iykizidnsbpdqlz80"))

(define rust-quote-1.0.26
  (crate-source "quote" "1.0.26"
                "1z521piwggwzs0rj4wjx4ma6af1g6f1h5dkp382y5akqyx5sy924"))

(define rust-quote-1.0.36
  (crate-source "quote" "1.0.36"
                "19xcmh445bg6simirnnd4fvkmp6v2qiwxh5f6rw4a70h76pnm9qg"))

(define rust-rand-0.8.5
  (crate-source "rand" "0.8.5"
                "013l6931nn7gkc23jz5mm3qdhf93jjf0fg64nz2lp4i51qd8vbrl"))

(define rust-rand-chacha-0.3.1
  (crate-source "rand_chacha" "0.3.1"
                "123x2adin558xbhvqb8w4f6syjsdkmqff8cxwhmjacpsl1ihmhg6"))

(define rust-rand-core-0.6.4
  (crate-source "rand_core" "0.6.4"
                "0b4j2v4cb5krak1pv6kakv4sz6xcwbrmy2zckc32hsigbrwy82zc"))

(define rust-redox-syscall-0.2.16
  (crate-source "redox_syscall" "0.2.16"
                "16jicm96kjyzm802cxdd1k9jmcph0db1a4lhslcnhjsvhp0mhnpv"))

(define rust-redox-syscall-0.4.1
  (crate-source "redox_syscall" "0.4.1"
                "1aiifyz5dnybfvkk4cdab9p2kmphag1yad6iknc7aszlxxldf8j7"))

(define rust-redox-syscall-0.5.3
  (crate-source "redox_syscall" "0.5.3"
                "1916m7abg9649gkif055pn5nsvqjhp70isy0v7gx1zgi01p8m41a"))

(define rust-regex-1.10.5
  (crate-source "regex" "1.10.5"
                "0zsiqk2sxc1kd46qw0yp87s2a14ialwyxinpl0k266ddkm1i64mr"))

(define rust-regex-1.7.2
  (crate-source "regex" "1.7.2"
                "0k41nmdyv4h2z8h3dk62bc2dai68y1n5g95xb3qhagldlbz6iqfc"))

(define rust-regex-automata-0.1.10
  (crate-source "regex-automata" "0.1.10"
                "0ci1hvbzhrfby5fdpf4ganhf7kla58acad9i1ff1p34dzdrhs8vc"))

(define rust-regex-automata-0.4.7
  (crate-source "regex-automata" "0.4.7"
                "1pwjdi4jckpbaivpl6x4v5g4crb37zr2wac93wlfsbzgqn6gbjiq"))

(define rust-regex-syntax-0.6.29
  (crate-source "regex-syntax" "0.6.29"
                "1qgj49vm6y3zn1hi09x91jvgkl2b1fiaq402skj83280ggfwcqpi"))

(define rust-regex-syntax-0.8.4
  (crate-source "regex-syntax" "0.8.4"
                "16r0kjy20vx33dr4mhasj5l1f87czas714x2fz6zl0f8wwxa0rks"))

(define rust-rustc-demangle-0.1.24
  (crate-source "rustc-demangle" "0.1.24"
                "07zysaafgrkzy2rjgwqdj2a8qdpsm6zv6f5pgpk9x0lm40z9b6vi"))

(define rust-rustix-0.36.11
  (crate-source "rustix" "0.36.11"
                "03ng1x426l4jklgj4418dg7bl5bzsg0zn9kc5m19xcisjv4nahfv"))

(define rust-rustix-0.38.34
  (crate-source "rustix" "0.38.34"
                "03vkqa2ism7q56rkifyy8mns0wwqrk70f4i4fd53r97p8b05xp3h"))

(define rust-rustls-pemfile-0.2.1
  (crate-source "rustls-pemfile" "0.2.1"
                "1jfi97lqnnnnxhmfy6ygrsp0x70m8wsdpaw45svvz1qc6vmymssy"))

(define rust-ryu-1.0.13
  (crate-source "ryu" "1.0.13"
                "0hchlxvjmsz51l06c7r8zwj45pm8bhc3x3czcih27rkx8v03j4zr"))

(define rust-ryu-1.0.18
  (crate-source "ryu" "1.0.18"
                "17xx2s8j1lln7iackzd9p0sv546vjq71i779gphjq923vjh5pjzk"))

(define rust-same-file-1.0.6
  (crate-source "same-file" "1.0.6"
                "00h5j1w87dmhnvbv9l8bic3y7xxsnjmssvifw2ayvgx9mb1ivz4k"))

(define rust-scoped-tls-1.0.1
  (crate-source "scoped-tls" "1.0.1"
                "15524h04mafihcvfpgxd8f4bgc3k95aclz8grjkg9a0rxcvn9kz1"))

(define rust-scopeguard-1.1.0
  (crate-source "scopeguard" "1.1.0"
                "1kbqm85v43rq92vx7hfiay6pmcga03vrjbbfwqpyj3pwsg3b16nj"))

(define rust-scopeguard-1.2.0
  (crate-source "scopeguard" "1.2.0"
                "0jcz9sd47zlsgcnm1hdw0664krxwb5gczlif4qngj2aif8vky54l"))

(define rust-scratch-1.0.5
  (crate-source "scratch" "1.0.5"
                "1hchqnh9ggsrisyaaasfqa0r484r75xh2lw87w6fcnz9bh1xp4hp"))

(define rust-semver-1.0.23
  (crate-source "semver" "1.0.23"
                "12wqpxfflclbq4dv8sa6gchdh92ahhwn4ci1ls22wlby3h57wsb1"))

(define rust-serde-1.0.158
  (crate-source "serde" "1.0.158"
                "1jfr4na9isxr3g5h61dyx15z9r35sc6p2b710n417vk386f4s7bp"))

(define rust-serde-1.0.204
  (crate-source "serde" "1.0.204"
                "04kwpwqz559xlhxkggmm8rjxqgywy5swam3kscwsicnbw1cgaxmw"))

(define rust-serde-derive-1.0.158
  (crate-source "serde_derive" "1.0.158"
                "1b9cqqbrg796hi9l4f4kw0qbnkm31hgcfsk9ny15ais85xqw20g8"))

(define rust-serde-derive-1.0.204
  (crate-source "serde_derive" "1.0.204"
                "08p25262mbmhsr2cg0508d5b1wvljj956rvpg0v3qgg6gc8pxkg0"))

(define rust-serde-json-1.0.120
  (crate-source "serde_json" "1.0.120"
                "1idpv3zxcvl76z2z47jgg1f1wjqdnhfc204asmd27qfam34j23af"))

(define rust-serde-json-1.0.94
  (crate-source "serde_json" "1.0.94"
                "1sh4bmv8964355080d4lzjwd2kazbvyz0cdbqq4kmafqr5ckllqw"))

(define rust-serde-urlencoded-0.7.1
  (crate-source "serde_urlencoded" "0.7.1"
                "1zgklbdaysj3230xivihs30qi5vkhigg323a9m62k8jwf4a1qjfk"))

(define rust-sha-1-0.10.1
  (crate-source "sha-1" "0.10.1"
                "1700fs5aiiailpd5h0ax4sgs2ngys0mqf3p4j0ry6j2p2zd8l1gm"))

(define rust-sha1-0.10.5
  (crate-source "sha1" "0.10.5"
                "18zb80sxn31kxdpl1ly6w17hkrvyf08zbxnpy8ckb6f3h3f96hph"))

(define rust-sha1-0.10.6
  (crate-source "sha1" "0.10.6"
                "1fnnxlfg08xhkmwf2ahv634as30l1i3xhlhkvxflmasi5nd85gz3"))

(define rust-sha2-0.10.6
  (crate-source "sha2" "0.10.6"
                "1h5xrrv2y06kr1gsz4pwrm3lsp206nm2gjxgbf21wfrfzsavgrl2"))

(define rust-sha2-0.10.8
  (crate-source "sha2" "0.10.8"
                "1j1x78zk9il95w9iv46dh9wm73r6xrgj32y6lzzw7bxws9dbfgbr"))

(define rust-shlex-1.1.0
  (crate-source "shlex" "1.1.0"
                "18zqcay2dgxgrd1r645mb79m4q745jcrqj659k11bwh99lx8bcj3"))

(define rust-shlex-1.3.0
  (crate-source "shlex" "1.3.0"
                "0r1y6bv26c1scpxvhg2cabimrmwgbp4p3wy6syj9n0c4s3q2znhg"))

(define rust-siphasher-0.3.10
  (crate-source "siphasher" "0.3.10"
                "1pi5sb2j2wi92zfqj6qxnk11vk1qq2plya5g2a5kzbwrd0hf7lvv"))

(define rust-siphasher-0.3.11
  (crate-source "siphasher" "0.3.11"
                "03axamhmwsrmh0psdw3gf7c0zc4fyl5yjxfifz9qfka6yhkqid9q"))

(define rust-slab-0.4.8
  (crate-source "slab" "0.4.8"
                "0bgwxig8gkqp6gz8rvrpdj6qwa10karnsxwx7wsj5ay8kcf3aa35"))

(define rust-slab-0.4.9
  (crate-source "slab" "0.4.9"
                "0rxvsgir0qw5lkycrqgb1cxsvxzjv9bmx73bk5y42svnzfba94lg"))

(define rust-smallvec-1.10.0
  (crate-source "smallvec" "1.10.0"
                "1q2k15fzxgwjpcdv3f323w24rbbfyv711ayz85ila12lg7zbw1x5"))

(define rust-smallvec-1.13.2
  (crate-source "smallvec" "1.13.2"
                "0rsw5samawl3wsw6glrsb127rx6sh89a8wyikicw6dkdcjd1lpiw"))

(define rust-socket2-0.4.9
  (crate-source "socket2" "0.4.9"
                "0qnn1r41jqj20m0a2nzzjgzndlmpg5maiyjchccaypfqxq8sk934"))

(define rust-socket2-0.5.7
  (crate-source "socket2" "0.5.7"
                "070r941wbq76xpy039an4pyiy3rfj7mp7pvibf1rcri9njq5wc6f"))

(define rust-string-cache-0.8.7
  (crate-source "string_cache" "0.8.7"
                "0fr90a54ibsrnfjq5la77yjd641g6vqv8f1v3pmpbxa2cbkkh4gr"))

(define rust-string-cache-codegen-0.5.2
  (crate-source "string_cache_codegen" "0.5.2"
                "1249fafaa7r3m67zxcbcw1bddanygv13r3209bvlzgi2ny4h5cvb"))

(define rust-strsim-0.10.0
  (crate-source "strsim" "0.10.0"
                "08s69r4rcrahwnickvi0kq49z524ci50capybln83mg6b473qivk"))

(define rust-strsim-0.11.1
  (crate-source "strsim" "0.11.1"
                "0kzvqlw8hxqb7y598w1s0hxlnmi84sg5vsipp3yg5na5d1rvba3x"))

(define rust-strsim-0.8.0
  (crate-source "strsim" "0.8.0"
                "0sjsm7hrvjdifz661pjxq5w4hf190hx53fra8dfvamacvff139cf"))

(define rust-syn-1.0.109
  (crate-source "syn" "1.0.109"
                "0ds2if4600bd59wsv7jjgfkayfzy3hnazs394kz6zdkmna8l3dkj"))

(define rust-syn-2.0.71
  (crate-source "syn" "2.0.71"
                "0qk40kmcmgmki1h4vns5j0aapsgd65xn44f32v6lnjs763vxqimi"))

(define rust-syn-2.0.8
  (crate-source "syn" "2.0.8"
                "1naaf3gpns6iqjb4zflyzgbgm5r47qqaszxhx8k9zav9zljjgh5w"))

(define rust-tempfile-3.10.1
  (crate-source "tempfile" "3.10.1"
                "1wdzz35ri168jn9al4s1g2rnsrr5ci91khgarc2rvpb3nappzdw5"))

(define rust-tempfile-3.4.0
  (crate-source "tempfile" "3.4.0"
                "158y3iq92s7pb7pwp7d7v0y6k79mcicfrs824jclndfd3apgf65g"))

(define rust-tendril-0.4.3
  (crate-source "tendril" "0.4.3"
                "1c3vip59sqwxn148i714nmkrvjzbk7105vj0h92s6r64bw614jnj"))

(define rust-termcolor-1.2.0
  (crate-source "termcolor" "1.2.0"
                "1dmrbsljxpfng905qkaxljlwjhv8h0i3969cbiv5rb7y8a4wymdy"))

(define rust-terminal-size-0.2.5
  (crate-source "terminal_size" "0.2.5"
                "0fmlla5frpwd42m119n4g02wrcjaz4ryy03by04hj77c5kfzv6jc"))

(define rust-terminal-size-0.3.0
  (crate-source "terminal_size" "0.3.0"
                "1xqdzdjq77smg41z67vg3qwrcilf1zf5330gdrgm22lyghmvzgi1"))

(define rust-textwrap-0.11.0
  (crate-source "textwrap" "0.11.0"
                "0q5hky03ik3y50s9sz25r438bc4nwhqc6dqwynv4wylc807n29nk"))

(define rust-thiserror-1.0.40
  (crate-source "thiserror" "1.0.40"
                "1b7bdhriasdsr99y39d50jz995xaz9sw3hsbb6z9kp6q9cqrm34p"))

(define rust-thiserror-1.0.63
  (crate-source "thiserror" "1.0.63"
                "092p83mf4p1vkjb2j6h6z96dan4raq2simhirjv12slbndq26d60"))

(define rust-thiserror-impl-1.0.40
  (crate-source "thiserror-impl" "1.0.40"
                "17sn41kyimc6s983aypkk6a45pcyrkbkvrw6rp407n5hqm16ligr"))

(define rust-thiserror-impl-1.0.63
  (crate-source "thiserror-impl" "1.0.63"
                "0qd21l2jjrkvnpr5da3l3b58v4wmrkn6aa0h1z5dg6kb8rc8nmd4"))

(define rust-tinyvec-1.6.0
  (crate-source "tinyvec" "1.6.0"
                "0l6bl2h62a5m44jdnpn7lmj14rd44via8180i7121fvm73mmrk47"))

(define rust-tinyvec-1.8.0
  (crate-source "tinyvec" "1.8.0"
                "0f5rf6a2wzyv6w4jmfga9iw7rp9fp5gf4d604xgjsf3d9wgqhpj4"))

(define rust-tinyvec-macros-0.1.1
  (crate-source "tinyvec_macros" "0.1.1"
                "081gag86208sc3y6sdkshgw3vysm5d34p431dzw0bshz66ncng0z"))

(define rust-tokio-1.26.0
  (crate-source "tokio" "1.26.0"
                "0r3gnz0zh669q9jm7xh8dz7irbnxjddbbrfflp42jyn2qc0is803"))

(define rust-tokio-1.38.1
  (crate-source "tokio" "1.38.1"
                "1ps6b9404r4w7psqwl2qxbhnf6cmvandaj4pw0wg85h6z2lsnb7b"))

(define rust-tokio-macros-1.8.2
  (crate-source "tokio-macros" "1.8.2"
                "1y3dphh8i4971wcfqxjhd662nain1i86rsf3y79mazr8vq7w0rnj"))

(define rust-tokio-macros-2.3.0
  (crate-source "tokio-macros" "2.3.0"
                "16nkan0x9b62hnqmjqcyd71j1mgpda2sv7gfm2mvbm39l2cfjnjz"))

(define rust-tokio-stream-0.1.12
  (crate-source "tokio-stream" "0.1.12"
                "04rkkibd980z21wfpnc6l1mbj4hq6gf9yidsixd4kgsxy1s2pdcg"))

(define rust-tokio-tungstenite-0.17.2
  (crate-source "tokio-tungstenite" "0.17.2"
                "10dingfgq7ch65dzv2j0q8k3ghdf3ihl6hp0fwfl145dpqaxs57p"))

(define rust-tokio-tungstenite-0.21.0
  (crate-source "tokio-tungstenite" "0.21.0"
                "0f5wj0crsx74rlll97lhw0wk6y12nhdnqvmnjx002hjn08fmcfy8"))

(define rust-tokio-util-0.7.11
  (crate-source "tokio-util" "0.7.11"
                "1qcz30db6m8lxkl61b3nic4bim1symi636nhbb3rmi3i6xxv9xlw"))

(define rust-tokio-util-0.7.7
  (crate-source "tokio-util" "0.7.7"
                "1cp6yx4789j6gvbp4xnbk7lpd7q0j2a2qd4g1pg2b4q0afadh9sl"))

(define rust-toml-0.5.11
  (crate-source "toml" "0.5.11"
                "0d2266nx8b3n22c7k24x4428z6di8n83a9n466jm7a2hipfz1xzl"))

(define rust-topological-sort-0.2.2
  (crate-source "topological-sort" "0.2.2"
                "0gcxahg24c058izagz642vs0kfb2zja48my3qrd0kkaf2d730s7a"))

(define rust-tower-service-0.3.2
  (crate-source "tower-service" "0.3.2"
                "0lmfzmmvid2yp2l36mbavhmqgsvzqf7r2wiwz73ml4xmwaf1rg5n"))

(define rust-tracing-0.1.37
  (crate-source "tracing" "0.1.37"
                "1f2fylc79xmbh7v53kak6qyw27njbx227rd64kb4bga8ilxc7s4c"))

(define rust-tracing-0.1.40
  (crate-source "tracing" "0.1.40"
                "1vv48dac9zgj9650pg2b4d0j3w6f3x9gbggf43scq5hrlysklln3"))

(define rust-tracing-core-0.1.30
  (crate-source "tracing-core" "0.1.30"
                "0fi1jz3jbzk3n7k379pwv3wfhn35c5gcwn000m2xh7xb1sx07sr4"))

(define rust-tracing-core-0.1.32
  (crate-source "tracing-core" "0.1.32"
                "0m5aglin3cdwxpvbg6kz0r9r0k31j48n0kcfwsp6l49z26k3svf0"))

(define rust-try-lock-0.2.4
  (crate-source "try-lock" "0.2.4"
                "1vc15paa4zi06ixsxihwbvfn24d708nsyg1ncgqwcrn42byyqa1m"))

(define rust-try-lock-0.2.5
  (crate-source "try-lock" "0.2.5"
                "0jqijrrvm1pyq34zn1jmy2vihd4jcrjlvsh4alkjahhssjnsn8g4"))

(define rust-tungstenite-0.17.3
  (crate-source "tungstenite" "0.17.3"
                "1q2czb80xb7hp7ipqi5d21716i52k8s7iz18xxzfwaccdbyr4yg2"))

(define rust-tungstenite-0.21.0
  (crate-source "tungstenite" "0.21.0"
                "1qaphb5kgwgid19p64grhv2b9kxy7f1059yy92l9kwrlx90sdwcy"))

(define rust-typenum-1.16.0
  (crate-source "typenum" "1.16.0"
                "1fhb9iaqyjn4dzn2vl86kxjhp4xpw5gynczlnqzf4x6rjgpn2ya9"))

(define rust-typenum-1.17.0
  (crate-source "typenum" "1.17.0"
                "09dqxv69m9lj9zvv6xw5vxaqx15ps0vxyy5myg33i0kbqvq0pzs2"))

(define rust-ucd-trie-0.1.5
  (crate-source "ucd-trie" "0.1.5"
                "10ggllapxq99cxxy179wbklmabj5fikm02233v4idf7djvcw8ycy"))

(define rust-ucd-trie-0.1.6
  (crate-source "ucd-trie" "0.1.6"
                "1ff4yfksirqs37ybin9aw71aa5gva00hw7jdxbw8w668zy964r7d"))

(define rust-unicase-2.6.0
  (crate-source "unicase" "2.6.0"
                "1xmlbink4ycgxrkjspp0mf7pghcx4m7vxq7fpfm04ikr2zk7pwsh"))

(define rust-unicase-2.7.0
  (crate-source "unicase" "2.7.0"
                "12gd74j79f94k4clxpf06l99wiv4p30wjr0qm04ihqk9zgdd9lpp"))

(define rust-unicode-bidi-0.3.13
  (crate-source "unicode-bidi" "0.3.13"
                "0q0l7rdkiq54pan7a4ama39dgynaf1mnjj1nddrq1w1zayjqp24j"))

(define rust-unicode-bidi-0.3.15
  (crate-source "unicode-bidi" "0.3.15"
                "0xcdxm7h0ydyprwpcbh436rbs6s6lph7f3gr527lzgv6lw053y88"))

(define rust-unicode-ident-1.0.12
  (crate-source "unicode-ident" "1.0.12"
                "0jzf1znfpb2gx8nr8mvmyqs1crnv79l57nxnbiszc7xf7ynbjm1k"))

(define rust-unicode-ident-1.0.8
  (crate-source "unicode-ident" "1.0.8"
                "1x4v4v95fv9gn5zbpm23sa9awjvmclap1wh1lmikmw9rna3llip5"))

(define rust-unicode-normalization-0.1.22
  (crate-source "unicode-normalization" "0.1.22"
                "08d95g7b1irc578b2iyhzv4xhsa4pfvwsqxcl9lbcpabzkq16msw"))

(define rust-unicode-normalization-0.1.23
  (crate-source "unicode-normalization" "0.1.23"
                "1x81a50h2zxigj74b9bqjsirxxbyhmis54kg600xj213vf31cvd5"))

(define rust-unicode-width-0.1.10
  (crate-source "unicode-width" "0.1.10"
                "12vc3wv0qwg8rzcgb9bhaf5119dlmd6lmkhbfy1zfls6n7jx3vf0"))

(define rust-unicode-width-0.1.13
  (crate-source "unicode-width" "0.1.13"
                "0p92vl8n7qc8mxz45xn6qbgi0259z96n32a158l6vj5bywwdadh3"))

(define rust-url-2.3.1
  (crate-source "url" "2.3.1"
                "0hs67jw257y0a7mj2p9wi0n61x8fc2vgwxg37y62nxkmmscwfs0d"))

(define rust-url-2.5.2
  (crate-source "url" "2.5.2"
                "0v2dx50mx7xzl9454cl5qmpjnhkbahmn59gd3apyipbgyyylsy12"))

(define rust-utf-8-0.7.6
  (crate-source "utf-8" "0.7.6"
                "1a9ns3fvgird0snjkd3wbdhwd3zdpc2h5gpyybrfr6ra5pkqxk09"))

(define rust-utf8parse-0.2.2
  (crate-source "utf8parse" "0.2.2"
                "088807qwjq46azicqwbhlmzwrbkz7l4hpw43sdkdyyk524vdxaq6"))

(define rust-vec-map-0.8.2
  (crate-source "vec_map" "0.8.2"
                "1481w9g1dw9rxp3l6snkdqihzyrd2f8vispzqmwjwsdyhw8xzggi"))

(define rust-version-check-0.9.4
  (crate-source "version_check" "0.9.4"
                "0gs8grwdlgh0xq660d7wr80x14vxbizmd8dbp29p2pdncx8lp1s9"))

(define rust-walkdir-2.3.3
  (crate-source "walkdir" "2.3.3"
                "16768hy32kcvghq7v4ci8llfjvdiwrwg6sj9nzcdiisnv9699prn"))

(define rust-walkdir-2.5.0
  (crate-source "walkdir" "2.5.0"
                "0jsy7a710qv8gld5957ybrnc07gavppp963gs32xk4ag8130jy99"))

(define rust-want-0.3.0
  (crate-source "want" "0.3.0"
                "181b2zmwfq389x9n2g1n37cvcvvdand832zz6v8i1l8wrdlaks0w"))

(define rust-want-0.3.1
  (crate-source "want" "0.3.1"
                "03hbfrnvqqdchb5kgxyavb9jabwza0dmh2vw5kg0dq8rxl57d9xz"))

(define rust-warp-0.3.3
  (crate-source "warp" "0.3.3"
                "0vfcm8ssfqg5an3imcbcd0id4j2zpi76civ1n0c3vz264vlqnyzd"))

(define rust-warp-0.3.7
  (crate-source "warp" "0.3.7"
                "07137zd13lchy5hxpspd0hs6sl19b0fv2zc1chf02nwnzw1d4y23"))

(define rust-wasi-0.11.0+wasi-snapshot-preview1
  (crate-source "wasi" "0.11.0+wasi-snapshot-preview1"
                "08z4hxwkpdpalxjps1ai9y7ihin26y9f476i53dv98v45gkqg3cw"))

(define rust-wasm-bindgen-0.2.84
  (crate-source "wasm-bindgen" "0.2.84"
                "0fx5gh0b4n6znfa3blz92wn1k4bbiysyq9m95s7rn3gk46ydry1i"))

(define rust-wasm-bindgen-0.2.92
  (crate-source "wasm-bindgen" "0.2.92"
                "1a4mcw13nsk3fr8fxjzf9kk1wj88xkfsmnm0pjraw01ryqfm7qjb"))

(define rust-wasm-bindgen-backend-0.2.84
  (crate-source "wasm-bindgen-backend" "0.2.84"
                "1ffc0wb293ha56i66f830x7f8aa2xql69a21lrasy1ncbgyr1klm"))

(define rust-wasm-bindgen-backend-0.2.92
  (crate-source "wasm-bindgen-backend" "0.2.92"
                "1nj7wxbi49f0rw9d44rjzms26xlw6r76b2mrggx8jfbdjrxphkb1"))

(define rust-wasm-bindgen-macro-0.2.84
  (crate-source "wasm-bindgen-macro" "0.2.84"
                "1idlq28awqhq8rclb22rn5xix82w9a4rgy11vkapzhzd1dygf8ac"))

(define rust-wasm-bindgen-macro-0.2.92
  (crate-source "wasm-bindgen-macro" "0.2.92"
                "09npa1srjjabd6nfph5yc03jb26sycjlxhy0c2a1pdrpx4yq5y51"))

(define rust-wasm-bindgen-macro-support-0.2.84
  (crate-source "wasm-bindgen-macro-support" "0.2.84"
                "1xm56lpi0rihh8ny7x085dgs3jdm47spgqflb98wghyadwq83zra"))

(define rust-wasm-bindgen-macro-support-0.2.92
  (crate-source "wasm-bindgen-macro-support" "0.2.92"
                "1dqv2xs8zcyw4kjgzj84bknp2h76phmsb3n7j6hn396h4ssifkz9"))

(define rust-wasm-bindgen-shared-0.2.84
  (crate-source "wasm-bindgen-shared" "0.2.84"
                "0pcvk1c97r1pprzfaxxn359r0wqg5bm33ylbwgjh8f4cwbvzwih0"))

(define rust-wasm-bindgen-shared-0.2.92
  (crate-source "wasm-bindgen-shared" "0.2.92"
                "15kyavsrna2cvy30kg03va257fraf9x00ny554vxngvpyaa0q6dg"))

(define rust-winapi-0.3.9
  (crate-source "winapi" "0.3.9"
                "06gl025x418lchw1wxj64ycr7gha83m44cjr5sarhynd9xkrm0sw"))

(define rust-winapi-i686-pc-windows-gnu-0.4.0
  (crate-source "winapi-i686-pc-windows-gnu" "0.4.0"
                "1dmpa6mvcvzz16zg6d5vrfy4bxgg541wxrcip7cnshi06v38ffxc"))

(define rust-winapi-util-0.1.5
  (crate-source "winapi-util" "0.1.5"
                "0y71bp7f6d536czj40dhqk0d55wfbbwqfp2ymqf1an5ibgl6rv3h"))

(define rust-winapi-util-0.1.8
  (crate-source "winapi-util" "0.1.8"
                "0svcgddd2rw06mj4r76gj655qsa1ikgz3d3gzax96fz7w62c6k2d"))

(define rust-winapi-x86-64-pc-windows-gnu-0.4.0
  (crate-source "winapi-x86_64-pc-windows-gnu" "0.4.0"
                "0gqq64czqb64kskjryj8isp62m2sgvx25yyj3kpc2myh85w24bki"))

(define rust-windows-0.46.0
  (crate-source "windows" "0.46.0"
                "098crdz9gxgy3614ygznqqhn28q097r498b3rg35584nd8gb9b6d"))

(define rust-windows-aarch64-gnullvm-0.42.2
  (crate-source "windows_aarch64_gnullvm" "0.42.2"
                "1y4q0qmvl0lvp7syxvfykafvmwal5hrjb4fmv04bqs0bawc52yjr"))

(define rust-windows-aarch64-gnullvm-0.48.5
  (crate-source "windows_aarch64_gnullvm" "0.48.5"
                "1n05v7qblg1ci3i567inc7xrkmywczxrs1z3lj3rkkxw18py6f1b"))

(define rust-windows-aarch64-gnullvm-0.52.6
  (crate-source "windows_aarch64_gnullvm" "0.52.6"
                "1lrcq38cr2arvmz19v32qaggvj8bh1640mdm9c2fr877h0hn591j"))

(define rust-windows-aarch64-msvc-0.42.2
  (crate-source "windows_aarch64_msvc" "0.42.2"
                "0hsdikjl5sa1fva5qskpwlxzpc5q9l909fpl1w6yy1hglrj8i3p0"))

(define rust-windows-aarch64-msvc-0.48.5
  (crate-source "windows_aarch64_msvc" "0.48.5"
                "1g5l4ry968p73g6bg6jgyvy9lb8fyhcs54067yzxpcpkf44k2dfw"))

(define rust-windows-aarch64-msvc-0.52.6
  (crate-source "windows_aarch64_msvc" "0.52.6"
                "0sfl0nysnz32yyfh773hpi49b1q700ah6y7sacmjbqjjn5xjmv09"))

(define rust-windows-core-0.52.0
  (crate-source "windows-core" "0.52.0"
                "1nc3qv7sy24x0nlnb32f7alzpd6f72l4p24vl65vydbyil669ark"))

(define rust-windows-i686-gnu-0.42.2
  (crate-source "windows_i686_gnu" "0.42.2"
                "0kx866dfrby88lqs9v1vgmrkk1z6af9lhaghh5maj7d4imyr47f6"))

(define rust-windows-i686-gnu-0.48.5
  (crate-source "windows_i686_gnu" "0.48.5"
                "0gklnglwd9ilqx7ac3cn8hbhkraqisd0n83jxzf9837nvvkiand7"))

(define rust-windows-i686-gnu-0.52.6
  (crate-source "windows_i686_gnu" "0.52.6"
                "02zspglbykh1jh9pi7gn8g1f97jh1rrccni9ivmrfbl0mgamm6wf"))

(define rust-windows-i686-gnullvm-0.52.6
  (crate-source "windows_i686_gnullvm" "0.52.6"
                "0rpdx1537mw6slcpqa0rm3qixmsb79nbhqy5fsm3q2q9ik9m5vhf"))

(define rust-windows-i686-msvc-0.42.2
  (crate-source "windows_i686_msvc" "0.42.2"
                "0q0h9m2aq1pygc199pa5jgc952qhcnf0zn688454i7v4xjv41n24"))

(define rust-windows-i686-msvc-0.48.5
  (crate-source "windows_i686_msvc" "0.48.5"
                "01m4rik437dl9rdf0ndnm2syh10hizvq0dajdkv2fjqcywrw4mcg"))

(define rust-windows-i686-msvc-0.52.6
  (crate-source "windows_i686_msvc" "0.52.6"
                "0rkcqmp4zzmfvrrrx01260q3xkpzi6fzi2x2pgdcdry50ny4h294"))

(define rust-windows-sys-0.42.0
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "windows-sys" "0.42.0"
                "19waf8aryvyq9pzk0gamgfwjycgzk4gnrazpfvv171cby0h1hgjs"))

(define rust-windows-sys-0.45.0
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "windows-sys" "0.45.0"
                "1l36bcqm4g89pknfp8r9rl1w4bn017q6a8qlx8viv0xjxzjkna3m"))

(define rust-windows-sys-0.48.0
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "windows-sys" "0.48.0"
                "1aan23v5gs7gya1lc46hqn9mdh8yph3fhxmhxlw36pn6pqc28zb7"))

(define rust-windows-sys-0.52.0
  ;; TODO REVIEW: Check bundled sources.
  (crate-source "windows-sys" "0.52.0"
                "0gd3v4ji88490zgb6b5mq5zgbvwv7zx1ibn8v3x83rwcdbryaar8"))

(define rust-windows-targets-0.42.2
  (crate-source "windows-targets" "0.42.2"
                "0wfhnib2fisxlx8c507dbmh97kgij4r6kcxdi0f9nk6l1k080lcf"))

(define rust-windows-targets-0.48.5
  (crate-source "windows-targets" "0.48.5"
                "034ljxqshifs1lan89xwpcy1hp0lhdh4b5n0d2z4fwjx2piacbws"))

(define rust-windows-targets-0.52.6
  (crate-source "windows-targets" "0.52.6"
                "0wwrx625nwlfp7k93r2rra568gad1mwd888h1jwnl0vfg5r4ywlv"))

(define rust-windows-x86-64-gnu-0.42.2
  (crate-source "windows_x86_64_gnu" "0.42.2"
                "0dnbf2xnp3xrvy8v9mgs3var4zq9v9yh9kv79035rdgyp2w15scd"))

(define rust-windows-x86-64-gnu-0.48.5
  (crate-source "windows_x86_64_gnu" "0.48.5"
                "13kiqqcvz2vnyxzydjh73hwgigsdr2z1xpzx313kxll34nyhmm2k"))

(define rust-windows-x86-64-gnu-0.52.6
  (crate-source "windows_x86_64_gnu" "0.52.6"
                "0y0sifqcb56a56mvn7xjgs8g43p33mfqkd8wj1yhrgxzma05qyhl"))

(define rust-windows-x86-64-gnullvm-0.42.2
  (crate-source "windows_x86_64_gnullvm" "0.42.2"
                "18wl9r8qbsl475j39zvawlidp1bsbinliwfymr43fibdld31pm16"))

(define rust-windows-x86-64-gnullvm-0.48.5
  (crate-source "windows_x86_64_gnullvm" "0.48.5"
                "1k24810wfbgz8k48c2yknqjmiigmql6kk3knmddkv8k8g1v54yqb"))

(define rust-windows-x86-64-gnullvm-0.52.6
  (crate-source "windows_x86_64_gnullvm" "0.52.6"
                "03gda7zjx1qh8k9nnlgb7m3w3s1xkysg55hkd1wjch8pqhyv5m94"))

(define rust-windows-x86-64-msvc-0.42.2
  (crate-source "windows_x86_64_msvc" "0.42.2"
                "1w5r0q0yzx827d10dpjza2ww0j8iajqhmb54s735hhaj66imvv4s"))

(define rust-windows-x86-64-msvc-0.48.5
  (crate-source "windows_x86_64_msvc" "0.48.5"
                "0f4mdp895kkjh9zv8dxvn4pc10xr7839lf5pa9l0193i2pkgr57d"))

(define rust-windows-x86-64-msvc-0.52.6
  (crate-source "windows_x86_64_msvc" "0.52.6"
                "1v7rb5cibyzx8vak29pdrk8nx9hycsjs4w0jgms08qk49jl6v7sq"))

(define-cargo-inputs lookup-cargo-inputs
  (mdbook-footnote =>
   (list rust-aho-corasick-0.7.20
         rust-ammonia-3.3.0
         rust-android-system-properties-0.1.5
         rust-ansi-term-0.12.1
         rust-anyhow-1.0.70
         rust-atty-0.2.14
         rust-autocfg-1.1.0
         rust-base64-0.13.1
         rust-bitflags-1.3.2
         rust-bitflags-2.0.2
         rust-block-buffer-0.10.4
         rust-bstr-1.4.0
         rust-bumpalo-3.12.0
         rust-byteorder-1.4.3
         rust-bytes-1.4.0
         rust-cc-1.0.79
         rust-cfg-if-1.0.0
         rust-chrono-0.4.24
         rust-clap-2.34.0
         rust-clap-4.1.12
         rust-clap-complete-4.1.5
         rust-clap-lex-0.3.3
         rust-codespan-reporting-0.11.1
         rust-core-foundation-sys-0.8.3
         rust-cpufeatures-0.2.5
         rust-crossbeam-channel-0.5.7
         rust-crossbeam-utils-0.8.15
         rust-crypto-common-0.1.6
         rust-cxx-1.0.93
         rust-cxx-build-1.0.93
         rust-cxxbridge-flags-1.0.93
         rust-cxxbridge-macro-1.0.93
         rust-digest-0.10.6
         rust-elasticlunr-rs-3.0.2
         rust-env-logger-0.10.0
         rust-errno-0.2.8
         rust-errno-dragonfly-0.1.2
         rust-fastrand-1.9.0
         rust-filetime-0.2.20
         rust-fnv-1.0.7
         rust-form-urlencoded-1.1.0
         rust-fsevent-sys-4.1.0
         rust-futf-0.1.5
         rust-futures-channel-0.3.27
         rust-futures-core-0.3.27
         rust-futures-macro-0.3.27
         rust-futures-sink-0.3.27
         rust-futures-task-0.3.27
         rust-futures-util-0.3.27
         rust-generic-array-0.14.6
         rust-getrandom-0.2.8
         rust-gitignore-1.0.7
         rust-glob-0.3.1
         rust-h2-0.3.16
         rust-handlebars-4.3.6
         rust-hashbrown-0.12.3
         rust-headers-0.3.8
         rust-headers-core-0.2.0
         rust-hermit-abi-0.1.19
         rust-hermit-abi-0.2.6
         rust-hermit-abi-0.3.1
         rust-html5ever-0.26.0
         rust-http-0.2.9
         rust-http-body-0.4.5
         rust-httparse-1.8.0
         rust-httpdate-1.0.2
         rust-humantime-2.1.0
         rust-hyper-0.14.25
         rust-iana-time-zone-0.1.54
         rust-iana-time-zone-haiku-0.1.1
         rust-idna-0.3.0
         rust-indexmap-1.9.2
         rust-inotify-0.9.6
         rust-inotify-sys-0.1.5
         rust-instant-0.1.12
         rust-io-lifetimes-1.0.9
         rust-is-terminal-0.4.5
         rust-itoa-1.0.6
         rust-js-sys-0.3.61
         rust-kqueue-1.0.7
         rust-kqueue-sys-1.0.3
         rust-lazy-static-1.4.0
         rust-libc-0.2.140
         rust-link-cplusplus-1.0.8
         rust-linux-raw-sys-0.1.4
         rust-lock-api-0.4.9
         rust-log-0.4.17
         rust-mac-0.1.1
         rust-maplit-1.0.2
         rust-markup5ever-0.11.0
         rust-mdbook-0.4.28
         rust-memchr-2.5.0
         rust-mime-0.3.17
         rust-mime-guess-2.0.4
         rust-mio-0.8.6
         rust-new-debug-unreachable-1.0.4
         rust-notify-5.1.0
         rust-notify-debouncer-mini-0.2.1
         rust-num-integer-0.1.45
         rust-num-traits-0.2.15
         rust-num-cpus-1.15.0
         rust-once-cell-1.17.1
         rust-opener-0.5.2
         rust-os-str-bytes-6.5.0
         rust-parking-lot-0.12.1
         rust-parking-lot-core-0.9.7
         rust-percent-encoding-2.2.0
         rust-pest-2.5.6
         rust-pest-derive-2.5.6
         rust-pest-generator-2.5.6
         rust-pest-meta-2.5.6
         rust-phf-0.10.1
         rust-phf-codegen-0.10.0
         rust-phf-generator-0.10.0
         rust-phf-shared-0.10.0
         rust-pin-project-1.0.12
         rust-pin-project-internal-1.0.12
         rust-pin-project-lite-0.2.9
         rust-pin-utils-0.1.0
         rust-ppv-lite86-0.2.17
         rust-precomputed-hash-0.1.1
         rust-proc-macro2-1.0.53
         rust-pulldown-cmark-0.9.2
         rust-quote-1.0.26
         rust-rand-0.8.5
         rust-rand-chacha-0.3.1
         rust-rand-core-0.6.4
         rust-redox-syscall-0.2.16
         rust-regex-1.7.2
         rust-regex-automata-0.1.10
         rust-regex-syntax-0.6.29
         rust-rustix-0.36.11
         rust-rustls-pemfile-0.2.1
         rust-ryu-1.0.13
         rust-same-file-1.0.6
         rust-scoped-tls-1.0.1
         rust-scopeguard-1.1.0
         rust-scratch-1.0.5
         rust-serde-1.0.158
         rust-serde-derive-1.0.158
         rust-serde-json-1.0.94
         rust-serde-urlencoded-0.7.1
         rust-sha-1-0.10.1
         rust-sha1-0.10.5
         rust-sha2-0.10.6
         rust-shlex-1.1.0
         rust-siphasher-0.3.10
         rust-slab-0.4.8
         rust-smallvec-1.10.0
         rust-socket2-0.4.9
         rust-string-cache-0.8.7
         rust-string-cache-codegen-0.5.2
         rust-strsim-0.8.0
         rust-strsim-0.10.0
         rust-syn-1.0.109
         rust-syn-2.0.8
         rust-tempfile-3.4.0
         rust-tendril-0.4.3
         rust-termcolor-1.2.0
         rust-terminal-size-0.2.5
         rust-textwrap-0.11.0
         rust-thiserror-1.0.40
         rust-thiserror-impl-1.0.40
         rust-tinyvec-1.6.0
         rust-tinyvec-macros-0.1.1
         rust-tokio-1.26.0
         rust-tokio-macros-1.8.2
         rust-tokio-stream-0.1.12
         rust-tokio-tungstenite-0.17.2
         rust-tokio-util-0.7.7
         rust-toml-0.5.11
         rust-topological-sort-0.2.2
         rust-tower-service-0.3.2
         rust-tracing-0.1.37
         rust-tracing-core-0.1.30
         rust-try-lock-0.2.4
         rust-tungstenite-0.17.3
         rust-typenum-1.16.0
         rust-ucd-trie-0.1.5
         rust-unicase-2.6.0
         rust-unicode-bidi-0.3.13
         rust-unicode-ident-1.0.8
         rust-unicode-normalization-0.1.22
         rust-unicode-width-0.1.10
         rust-url-2.3.1
         rust-utf-8-0.7.6
         rust-vec-map-0.8.2
         rust-version-check-0.9.4
         rust-walkdir-2.3.3
         rust-want-0.3.0
         rust-warp-0.3.3
         rust-wasi-0.11.0+wasi-snapshot-preview1
         rust-wasm-bindgen-0.2.84
         rust-wasm-bindgen-backend-0.2.84
         rust-wasm-bindgen-macro-0.2.84
         rust-wasm-bindgen-macro-support-0.2.84
         rust-wasm-bindgen-shared-0.2.84
         rust-winapi-0.3.9
         rust-winapi-i686-pc-windows-gnu-0.4.0
         rust-winapi-util-0.1.5
         rust-winapi-x86-64-pc-windows-gnu-0.4.0
         rust-windows-0.46.0
         rust-windows-sys-0.42.0
         rust-windows-sys-0.45.0
         rust-windows-targets-0.42.2
         rust-windows-aarch64-gnullvm-0.42.2
         rust-windows-aarch64-msvc-0.42.2
         rust-windows-i686-gnu-0.42.2
         rust-windows-i686-msvc-0.42.2
         rust-windows-x86-64-gnu-0.42.2
         rust-windows-x86-64-gnullvm-0.42.2
         rust-windows-x86-64-msvc-0.42.2))
  (mdbook-image-size =>
   (list rust-addr2line-0.22.0
         rust-adler-1.0.2
         rust-aho-corasick-1.1.3
         rust-ammonia-4.0.0
         rust-android-tzdata-0.1.1
         rust-android-system-properties-0.1.5
         rust-anstream-0.6.14
         rust-anstyle-1.0.7
         rust-anstyle-parse-0.2.4
         rust-anstyle-query-1.1.0
         rust-anstyle-wincon-3.0.3
         rust-anyhow-1.0.86
         rust-autocfg-1.3.0
         rust-backtrace-0.3.73
         rust-base64-0.21.7
         rust-bitflags-1.3.2
         rust-bitflags-2.6.0
         rust-block-buffer-0.10.4
         rust-bstr-1.9.1
         rust-bumpalo-3.16.0
         rust-byteorder-1.5.0
         rust-bytes-1.6.1
         rust-cc-1.1.5
         rust-cfg-if-1.0.0
         rust-chrono-0.4.38
         rust-clap-4.5.9
         rust-clap-builder-4.5.9
         rust-clap-complete-4.5.8
         rust-clap-lex-0.7.1
         rust-colorchoice-1.0.1
         rust-core-foundation-sys-0.8.6
         rust-cpufeatures-0.2.12
         rust-crossbeam-channel-0.5.13
         rust-crossbeam-deque-0.8.5
         rust-crossbeam-epoch-0.9.18
         rust-crossbeam-utils-0.8.20
         rust-crypto-common-0.1.6
         rust-data-encoding-2.6.0
         rust-dbus-0.9.7
         rust-digest-0.10.7
         rust-elasticlunr-rs-3.0.2
         rust-env-filter-0.1.0
         rust-env-logger-0.11.3
         rust-equivalent-1.0.1
         rust-errno-0.3.9
         rust-fastrand-2.1.0
         rust-filetime-0.2.23
         rust-fnv-1.0.7
         rust-form-urlencoded-1.2.1
         rust-fsevent-sys-4.1.0
         rust-futf-0.1.5
         rust-futures-channel-0.3.30
         rust-futures-core-0.3.30
         rust-futures-macro-0.3.30
         rust-futures-sink-0.3.30
         rust-futures-task-0.3.30
         rust-futures-util-0.3.30
         rust-generic-array-0.14.7
         rust-getopts-0.2.21
         rust-getrandom-0.2.15
         rust-gimli-0.29.0
         rust-globset-0.4.14
         rust-h2-0.3.26
         rust-handlebars-5.1.2
         rust-hashbrown-0.14.5
         rust-headers-0.3.9
         rust-headers-core-0.2.0
         rust-hermit-abi-0.3.9
         rust-html5ever-0.27.0
         rust-http-0.2.12
         rust-http-1.1.0
         rust-http-body-0.4.6
         rust-httparse-1.9.4
         rust-httpdate-1.0.3
         rust-humantime-2.1.0
         rust-hyper-0.14.30
         rust-iana-time-zone-0.1.60
         rust-iana-time-zone-haiku-0.1.2
         rust-idna-0.5.0
         rust-ignore-0.4.22
         rust-indexmap-2.2.6
         rust-inotify-0.9.6
         rust-inotify-sys-0.1.5
         rust-is-terminal-polyfill-1.70.0
         rust-itoa-1.0.11
         rust-js-sys-0.3.69
         rust-kqueue-1.0.8
         rust-kqueue-sys-1.0.4
         rust-libc-0.2.155
         rust-libdbus-sys-0.2.5
         rust-linux-raw-sys-0.4.14
         rust-lock-api-0.4.12
         rust-log-0.4.22
         rust-mac-0.1.1
         rust-maplit-1.0.2
         rust-markup5ever-0.12.1
         rust-mdbook-0.4.40
         rust-memchr-2.7.4
         rust-mime-0.3.17
         rust-mime-guess-2.0.5
         rust-miniz-oxide-0.7.4
         rust-mio-0.8.11
         rust-new-debug-unreachable-1.0.6
         rust-normpath-1.2.0
         rust-notify-6.1.1
         rust-notify-debouncer-mini-0.4.1
         rust-num-traits-0.2.19
         rust-num-cpus-1.16.0
         rust-object-0.36.1
         rust-once-cell-1.19.0
         rust-opener-0.7.1
         rust-parking-lot-0.12.3
         rust-parking-lot-core-0.9.10
         rust-pathdiff-0.2.1
         rust-percent-encoding-2.3.1
         rust-pest-2.7.11
         rust-pest-derive-2.7.11
         rust-pest-generator-2.7.11
         rust-pest-meta-2.7.11
         rust-phf-0.11.2
         rust-phf-codegen-0.11.2
         rust-phf-generator-0.10.0
         rust-phf-generator-0.11.2
         rust-phf-shared-0.10.0
         rust-phf-shared-0.11.2
         rust-pin-project-1.1.5
         rust-pin-project-internal-1.1.5
         rust-pin-project-lite-0.2.14
         rust-pin-utils-0.1.0
         rust-pkg-config-0.3.30
         rust-ppv-lite86-0.2.17
         rust-precomputed-hash-0.1.1
         rust-proc-macro2-1.0.86
         rust-pulldown-cmark-0.10.3
         rust-pulldown-cmark-0.11.0
         rust-pulldown-cmark-escape-0.10.1
         rust-pulldown-cmark-escape-0.11.0
         rust-quote-1.0.36
         rust-rand-0.8.5
         rust-rand-chacha-0.3.1
         rust-rand-core-0.6.4
         rust-redox-syscall-0.4.1
         rust-redox-syscall-0.5.3
         rust-regex-1.10.5
         rust-regex-automata-0.4.7
         rust-regex-syntax-0.8.4
         rust-rustc-demangle-0.1.24
         rust-rustix-0.38.34
         rust-ryu-1.0.18
         rust-same-file-1.0.6
         rust-scoped-tls-1.0.1
         rust-scopeguard-1.2.0
         rust-semver-1.0.23
         rust-serde-1.0.204
         rust-serde-derive-1.0.204
         rust-serde-json-1.0.120
         rust-serde-urlencoded-0.7.1
         rust-sha1-0.10.6
         rust-sha2-0.10.8
         rust-shlex-1.3.0
         rust-siphasher-0.3.11
         rust-slab-0.4.9
         rust-smallvec-1.13.2
         rust-socket2-0.5.7
         rust-string-cache-0.8.7
         rust-string-cache-codegen-0.5.2
         rust-strsim-0.11.1
         rust-syn-2.0.71
         rust-tempfile-3.10.1
         rust-tendril-0.4.3
         rust-terminal-size-0.3.0
         rust-thiserror-1.0.63
         rust-thiserror-impl-1.0.63
         rust-tinyvec-1.8.0
         rust-tinyvec-macros-0.1.1
         rust-tokio-1.38.1
         rust-tokio-macros-2.3.0
         rust-tokio-tungstenite-0.21.0
         rust-tokio-util-0.7.11
         rust-toml-0.5.11
         rust-topological-sort-0.2.2
         rust-tower-service-0.3.2
         rust-tracing-0.1.40
         rust-tracing-core-0.1.32
         rust-try-lock-0.2.5
         rust-tungstenite-0.21.0
         rust-typenum-1.17.0
         rust-ucd-trie-0.1.6
         rust-unicase-2.7.0
         rust-unicode-bidi-0.3.15
         rust-unicode-ident-1.0.12
         rust-unicode-normalization-0.1.23
         rust-unicode-width-0.1.13
         rust-url-2.5.2
         rust-utf-8-0.7.6
         rust-utf8parse-0.2.2
         rust-version-check-0.9.4
         rust-walkdir-2.5.0
         rust-want-0.3.1
         rust-warp-0.3.7
         rust-wasi-0.11.0+wasi-snapshot-preview1
         rust-wasm-bindgen-0.2.92
         rust-wasm-bindgen-backend-0.2.92
         rust-wasm-bindgen-macro-0.2.92
         rust-wasm-bindgen-macro-support-0.2.92
         rust-wasm-bindgen-shared-0.2.92
         rust-winapi-0.3.9
         rust-winapi-i686-pc-windows-gnu-0.4.0
         rust-winapi-util-0.1.8
         rust-winapi-x86-64-pc-windows-gnu-0.4.0
         rust-windows-core-0.52.0
         rust-windows-sys-0.48.0
         rust-windows-sys-0.52.0
         rust-windows-targets-0.48.5
         rust-windows-targets-0.52.6
         rust-windows-aarch64-gnullvm-0.48.5
         rust-windows-aarch64-gnullvm-0.52.6
         rust-windows-aarch64-msvc-0.48.5
         rust-windows-aarch64-msvc-0.52.6
         rust-windows-i686-gnu-0.48.5
         rust-windows-i686-gnu-0.52.6
         rust-windows-i686-gnullvm-0.52.6
         rust-windows-i686-msvc-0.48.5
         rust-windows-i686-msvc-0.52.6
         rust-windows-x86-64-gnu-0.48.5
         rust-windows-x86-64-gnu-0.52.6
         rust-windows-x86-64-gnullvm-0.48.5
         rust-windows-x86-64-gnullvm-0.52.6
         rust-windows-x86-64-msvc-0.48.5
         rust-windows-x86-64-msvc-0.52.6)))
