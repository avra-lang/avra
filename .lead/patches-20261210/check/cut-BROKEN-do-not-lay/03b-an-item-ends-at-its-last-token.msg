std-syntax, std-avra: an item ends at its last token and what follows it on its line

The text after a file's last item belonged to that item, so a fn added at the end of a file moved the fn above it too. It is
no item's now, and the break that ends an item is a token of its own after it: an item's tree no longer says whether another
stands below.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
