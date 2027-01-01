/* there is one thread in the browser's circuit, so nobody may choose a processor for it */
int pthread_getaffinity_np(void *t, unsigned long n, void *s) { return 1; }
int pthread_setaffinity_np(void *t, unsigned long n, const void *s) { return 1; }
int sched_getcpu(void) { return 0; }
