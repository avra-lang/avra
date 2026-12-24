// One process's first call into LLVM, made the way its argument names.
#include <pthread.h>
#include <stdio.h>
#include <string.h>

double LLVMAddGlobal(long, long, long, long, long, long, long, long, long, long,
                     double, double, double, double, double, double, double, double, double, double);

typedef struct { long at[6]; } Wide;

Wide LLVMAddFunction(long, long);

static double filled(void) {
    return LLVMAddGlobal(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5);
}

#define THREADS 8
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t all_here = PTHREAD_COND_INITIALIZER;
static int here = 0;

// Every thread waits for the last, so their first calls are made at once.
static void* at_once(void* answer) {
    pthread_mutex_lock(&lock);
    if (++here == THREADS) pthread_cond_broadcast(&all_here);
    while (here < THREADS) pthread_cond_wait(&all_here, &lock);
    pthread_mutex_unlock(&lock);
    *(double*)answer = filled();
    return NULL;
}

int main(int count, char** words) {
    const char* way = count > 1 ? words[1] : "";
    if (strcmp(way, "filled") == 0) printf("%.1f %.1f\n", filled(), filled());
    if (strcmp(way, "wide") == 0) {
        Wide w = LLVMAddFunction(9, 4);
        printf("%ld %ld %ld %ld %ld %ld\n", w.at[0], w.at[1], w.at[2], w.at[3], w.at[4], w.at[5]);
    }
    if (strcmp(way, "threads") == 0) {
        pthread_t threads[THREADS];
        double answers[THREADS];
        for (int i = 0; i < THREADS; i++) pthread_create(&threads[i], NULL, at_once, &answers[i]);
        for (int i = 0; i < THREADS; i++) pthread_join(threads[i], NULL);
        for (int i = 0; i < THREADS; i++) printf("%.1f ", answers[i]);
        printf("\n");
    }
    return 0;
}
