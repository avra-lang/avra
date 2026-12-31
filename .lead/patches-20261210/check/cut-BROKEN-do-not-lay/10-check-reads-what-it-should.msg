avra3: check reads what it should: an instance that declares is a declaration, and the old compiler's tests are left out

- An instance at a file's top whose component has `declares` is a declaration, exported or not, and a fn of its file reads
  it. `export` says only who else may. What a private instance makes is private, kept apart from a sibling file's own of
  the name. An instance that declares nothing is a statement of its file's run: "a fn cannot read it", and why.
- A name one file exports and another of its module keeps private is refused; two files that each keep one private are not.
- A bare name that is a whole argument of a member's mark is a word its generator is handed, and nothing need declare it.
- A package's own tests may import it by its full name, and read what they may by the short one.
- Files ending `_test.av` are the old compiler's: left out, one line saying how many.

Left out today, 968 files: std-avrac 459, cli 81, std-ui 63, std-http 54, std-program 53, wisp 34, std-relation 33,
std-db 20, std-sqlite 20, std-queue_store 16, std-validate 14, std-process 10; std-json, std-net, std-test 8 each;
std-action 7; dev, std-grammar, std-io, std-mcp, std-tls 6 each; std-queue 5, std-ui_gallery 4; site, std-cli, std-config,
std-http_message, std-time 3 each; std-compress, std-errors, std-http_compress, std-https, std-openapi, std-path, std-sql,
std-url 2 each; std-assets, std-convert, std-crud, std-hash, std-http_session, std-task, std-testing, std-toml, std-ui_http,
wisp2 1 each.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
