;;; home/ports.sexp — host TCP ports that are taken.  DATA ONLY.
;;;
;;; Read with `read' by (home ports); home.scm fails to build when two
;;; entries share a port.  A service of this repository that listens on
;;; the host takes its port from here (`host-port'), never a literal.
;;; Ports taken by programs outside this repository are listed too, so a
;;; new service does not collide with them.
;;;
;;; (port NUMBER
;;;   :name SYMBOL        unique, what `host-port' is called with
;;;   :bind STRING        listen address ("127.0.0.1" for loopback only)
;;;   :owner STRING       where it is defined
;;;   :containers BOOL    #t: sem-dev-container agents reach it through
;;;                       pasta (-T, i.e. --forward-port)
;;;   :note STRING)

(port 7331
  :name searxng
  :bind "127.0.0.1"
  :owner "home/services.scm (quadlet searxng)"
  :containers #t
  :note "SearXNG for the Emacs Desktop and the agents.  IANA: inside the 7300-7359 range of 'swx' (The Swiss Exchange), unused here.")

(port 7332
  :name github-ro-mcp
  :bind "127.0.0.1"
  :owner "home/mcp.scm (github-ro-mcp.service)"
  :containers #t
  :note "Read-only GitHub MCP for the agents (agents/github-ro-mcp).  IANA: same 'swx' range; no known default user of 7332.")

;;; Taken by the host, outside this repository (`ss -ltnH', 2026-12-23).

(port 53
  :name dns-stub
  :bind "127.0.0.53, 127.0.0.54"
  :owner "systemd-resolved (Fedora)"
  :containers #f
  :note "DNS stub resolver.")

(port 631
  :name cups
  :bind "127.0.0.1, [::1]"
  :owner "cupsd (Fedora)"
  :containers #f
  :note "Printing (IPP).")

(port 5355
  :name llmnr
  :bind "0.0.0.0, [::]"
  :owner "systemd-resolved (Fedora)"
  :containers #f
  :note "LLMNR name resolution; the only listener on all interfaces.")

(port 11434
  :name ollama
  :bind "127.0.0.1"
  :owner "ollama (host, not managed here)"
  :containers #f
  :note "Ollama API.  The registry marks OLLAMA_API_KEY for revocation; whether ollama itself stays is open.")
