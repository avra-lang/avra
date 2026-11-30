# A place in another file

A finding and a fix spell a place in another file ONE way: the file as a path from the
directory of the file the finding is about (`elsewhere`), the place counted from that
file's start. `FoundFix.elsewhere` brought it for a fix; `Found.elsewhere` and
`LawFinding.elsewhere` carry it for a finding, and `finding_diag` resolves both through the
one `relative_to`.

The path is made by one verb, `file_from` (compiler/item_uses.av): within one package the
relative path (`path_from`, which the manifest's own path asks too), into another package
the directory a manifest row of the finding's package names it at, from that package's
root. A package no row names has no path, and a finding there stays where it was said.

A refusal in code a template wrote is said where the template wrote it
(`template_place`, compiler/item_refused.av): in the finding's own file, in the item that
holds the place; in the template's file, `elsewhere`. A copied node keeps its template's
offsets (`spanned_home`), so the place needs no translation — only the file needs naming.

A finding with no place in its own file is passed through untouched by `finding_in_file`,
exactly as a fix that writes elsewhere is.
