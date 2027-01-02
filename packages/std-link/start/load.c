/* A LIBRARY LOADED AND NOTHING MORE: the system judges a file the first time it is loaded, so one loaded here is judged
   before a program waits for it. */
#include <dlfcn.h>

int main(int argc, char** argv) { return argc > 1 && dlopen(argv[1], RTLD_NOW | RTLD_LOCAL) ? 0 : 1; }
