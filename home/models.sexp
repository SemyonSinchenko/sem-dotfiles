;;; home/models.sexp — local model weights (GGUF) that Guix downloads.
;;;
;;; Pure data, read with `read' by home/models.scm (never evaluated).  One
;;; form per file:
;;;   (gguf NAME :repo "OWNER/REPO" :revision "COMMIT" :file "FILE.gguf"
;;;         :sha256 "HEX" :size BYTES :license "..." :note "...")
;;; :revision is the Hugging Face repository commit, :sha256 and :size are
;;; those of the file at that commit (the LFS metadata of the Hugging Face
;;; API).  Guix fetches https://huggingface.co/REPO/resolve/REVISION/FILE,
;;; checks the hash and links it into ~/.local/share/models/gguf/FILE.
;;; A file dropped from this list leaves the store with the last home
;;; generation that uses it (make home-gc).
;;;
;;; Instruct models up to about 2B parameters, for local runs on the CPU.
;;; The lexicon-cli keys (1.2b, 2b, 0.8b) need exactly these file names.

(gguf lfm2.5-1.2b-instruct
      :repo "LiquidAI/LFM2.5-1.2B-Instruct-GGUF"
      :revision "8ed288026e23958ad9dfa92d53ed773a8eee7125"
      :file "LFM2.5-1.2B-Instruct-Q4_K_M.gguf"
      :sha256 "b1b3de114215d9507409a662a501a631095a479a419584e8a2ded6304b19b4f5"
      :size 730895168
      :license "lfm1.0 (LICENSE in the repository)"
      :note "lexicon-cli default (1.2b); fast general instruct model")

(gguf lfm3-1.7b
      :repo "LiquidAI/LFM3-1.7B-GGUF"
      :revision "cd0c74c575b5c416f3011b5b4c298077f26ca8c2"
      :file "LFM3-1.7B-Q4_K_M.gguf"
      :sha256 "3793e1e6e2266919d6e015287221b41100175a98eddaba92e111aed3b05c93c4"
      :size 1099627808
      :license "lfm1.0 (LICENSE in the repository)"
      :note "Liquid's newest small model (2026-10), 256k context")

(gguf qwen3.5-2b
      :repo "bartowski/Qwen_Qwen3.5-2B-GGUF"
      :revision "7d26695454df6de5fbcce2e58681e62dae06ce43"
      :file "Qwen_Qwen3.5-2B-Q4_K_M.gguf"
      :sha256 "57a1085840f497d764a7fc5d346922dbde961efb54cc792ea81d694fd846a1d8"
      :size 1396198496
      :license "Apache-2.0"
      :note "lexicon-cli 2b; strong multilingual model")

(gguf qwen3.5-0.8b
      :repo "bartowski/Qwen_Qwen3.5-0.8B-GGUF"
      :revision "f36b1ea49a332ede8fe5f389bbf5b3575ef71f48"
      :file "Qwen_Qwen3.5-0.8B-Q8_0.gguf"
      :sha256 "7182e2362766bb9569209bbc24cf1a4cdfbb8ab161babdb2080c84fa62c08c2f"
      :size 835325024
      :license "Apache-2.0"
      :note "lexicon-cli 0.8b; smallest usable model")

(gguf minicpm5-1b
      :repo "openbmb/MiniCPM5-1B-GGUF"
      :revision "5385560dd3e232bcc3577fd9442c332cad2facbd"
      :file "MiniCPM5-1B-Q4_K_M.gguf"
      :sha256 "81b64d05a23b17b34c475f42b3e72fbde62d4b92cc34541f7a8031d0752deafa"
      :size 688065920
      :license "Apache-2.0"
      :note "OpenBMB's 1B (2026-05), 128k context")

(gguf hy-mt3-1.8b
      :repo "tencent/Hy-MT3-1.8B-GGUF"
      :revision "02969629feae5b30a9c084179517a5de188f8862"
      :file "Hy-MT3-1.8B-Q4_K_M.gguf"
      :sha256 "bae6e591103654ff43ef0de7d1492f6e6df1f955505f6bb2cc52e86fc399a942"
      :size 1348432160
      :license "Apache-2.0"
      :note "Tencent's translation model (2026-11): text translation, ru/en included")
