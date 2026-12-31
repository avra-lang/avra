// the recorder alone: runs, cells and answers told by hand
#include "avra_runtime.h"
#include <stdio.h>
#include <stdlib.h>
#include "avra_box.h"
void* avra_array_sized(int64_t);
static void spin(void){ for(volatile int i=0;i<200000;i++); }
static int64_t run(const char* n, int64_t a, void* box, void* reads, void* writes, int64_t answer){
  int64_t f=avra_rework_open(n); avra_rework_word(f,a); if(box) avra_rework_box(f,box);
  if(reads) avra_rework_read(reads); if(writes) avra_rework_wrote(writes); spin();
  avra_rework_answer(f); avra_rework_word(f,answer); avra_rework_close(f); return f; }
static void* list(int64_t a,int64_t b){ void* p=avra_array_sized(2); avra_array_push(p,a); avra_array_push(p,b); return p; }
int main(void){
  void* old=avra_array_sized(1); avra_array_push(old,0); avra_rework_born(old);
  int64_t m=avra_rework_open("main");
  for(int i=0;i<10;i++){ run("equal_boxes",1,list(3,4),0,0,0); run("last_differs",1,list(3,i),0,0,0);
    run("alike",1,0,old,0,5); run("moving",1,0,old,0,i); run("writes",1,0,0,old,0);
    int64_t f=avra_rework_open("outer"); void* c=avra_array_sized(1); avra_array_push(c,0); avra_rework_born(c); avra_rework_read(c); avra_rework_wrote(c); run("inner",2,0,c,c,0); avra_rework_answer(f); avra_rework_close(f);
    int64_t g=avra_rework_open("asker"); int64_t q=avra_rework_ask("question"); avra_rework_world(); spin(); avra_rework_close(q); avra_rework_close(g); }
  avra_rework_close(m); }
