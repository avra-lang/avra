avra3: the tools a package asks of the same generators keep one frontier

A generator's tool is a program in a directory named by what it holds, built there once. Each kept a frontier of its own
that no later build took up: 720 of the 731 frontiers of this Mac's store were such, about 1.7 MB each. A tool's build now
keeps its frontier under the package that asked and the packages whose generators it runs, so the next tool takes up what
the last one learned and there is one to keep. A program built by no maker keeps its own, as before.

Specs: generators_spec, two cases added.
