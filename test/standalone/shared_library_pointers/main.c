#include <stdio.h>

extern int table[8];
extern int weak_table[8];

/* Pointers to several elements of one array of a shared library: next to
   each other, with other data between them, and one element twice. */
struct entry {
    int *pointer;
    long value;
};

static int *volatile pointers[] = {&table[5], &table[1], &table[1], &table[7], &table[0]};
static volatile struct entry entries[] = {{&table[3], 3}, {&table[6], 6}, {&table[3], 3}, {&table[2], 2}, {&table[3], 3}};
static int *volatile weak_pointers[] = {&weak_table[5], &weak_table[1], &weak_table[1], &weak_table[7], &weak_table[0]};
static volatile struct entry weak_entries[] = {{&weak_table[3], 3}, {&weak_table[6], 6}, {&weak_table[3], 3}, {&weak_table[2], 2}, {&weak_table[3], 3}};

static const int values[] = {5, 1, 1, 7, 0};

static int check(const char *name, int index, int *pointer, int *array, long value) {
    if (pointer == &array[value]) return 0;
    fprintf(stderr, "%s[%d] points %ld bytes into the array, not to element %ld\n", name, index,
            (long)((char *)pointer - (char *)array), value);
    return 1;
}

int main(void) {
    int wrong = 0;
    for (int i = 0; i < 5; i++) {
        wrong += check("pointers", i, pointers[i], table, values[i]);
        wrong += check("entries", i, entries[i].pointer, table, entries[i].value);
        wrong += check("weak_pointers", i, weak_pointers[i], weak_table, values[i]);
        wrong += check("weak_entries", i, weak_entries[i].pointer, weak_table, weak_entries[i].value);
    }
    return wrong != 0;
}
