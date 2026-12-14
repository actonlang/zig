enum color { RED, GREEN };
struct inner { int x; };
union either { int i; float f; };
typedef double vec4 __attribute__((vector_size(32)));
struct outer {
    long count;
    char letter;
    enum color color;
    _Bool flag;
    double ratio;
    _Complex double wave;
    void *data;
    int items[2];
    _Atomic(void *) next;
    struct inner in;
    union either u;
    vec4 lanes;
    int (*fn)(void);
};

// The classes that Clang gives these types
#define CLASS_OF(f) __builtin_classify_type(((struct outer *)0)->f)
_Static_assert(CLASS_OF(count) == 1, "long is an integer");
_Static_assert(CLASS_OF(letter) == 1, "char is an integer");
_Static_assert(CLASS_OF(color) == 1, "an enum is an integer");
_Static_assert(CLASS_OF(flag) == 4, "_Bool is a boolean");
_Static_assert(CLASS_OF(ratio) == 8, "double is real");
_Static_assert(CLASS_OF(wave) == 9, "_Complex double is complex");
_Static_assert(CLASS_OF(data) == 5, "void * is a pointer");
_Static_assert(CLASS_OF(items) == 5, "an array is the pointer it decays to");
_Static_assert(CLASS_OF(next) == 5, "_Atomic(void *) is void *");
_Static_assert(CLASS_OF(in) == 12, "a struct is a record");
_Static_assert(CLASS_OF(u) == 13, "a union is a union");
_Static_assert(CLASS_OF(lanes) == 19, "a vector is a vector");
_Static_assert(CLASS_OF(fn) == 5, "a function pointer is a pointer");

// A C compiler emits no symbol for a static inline function, so Zig code
// that calls one calls the translation of its body.

static inline int publish(int *slot, int value) {
    __asm__ __volatile__("" : : : "memory");
    *slot = value;
    __asm__ __volatile__("" ::: "memory");
    return *slot;
}

static inline double lane(vec4 v, int i) {
    return v[i];
}

static inline double lane_sum(vec4 v) {
    double sum = 0;
    for (int i = 0; i < 4; i++)
        sum += v[i];
    return sum + v[0];
}

static inline long long cast_unsigned_long(unsigned long n) {
    return (long long)n;
}

static inline long long return_unsigned_long(unsigned long n) {
    return n;
}

static inline long return_unsigned_int(unsigned int n) {
    return n;
}
