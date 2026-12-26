int three(void);

static int table[4] = {4, 3, 2, 1};

// With the sanitizer this calls a handler when the index is out of bounds.
int main(void) {
    return table[three()] - 1;
}
