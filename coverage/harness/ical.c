/* Reads an iCalendar stream with libical (icalparser_parse_string): every component, property, parameter and value,
   and then expands every recurrence rule (up to 100 occurrences of each), as a calendar does. Exit 0: libical took it.
   1: it said no. libical does not stop at what it cannot read: it puts an X-LIC-ERROR property in its place, and those
   count as a no. The expansion stops after half a second: a rule can ask for something rare at a short interval (every
   89 minutes, on the 4th of December), which libical finds by stepping through every one; the verdict is the parser's,
   before it. */
#include <libical/ical.h>
#include <setjmp.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/time.h>

#define MAX_BYTES (64L * 1024 * 1024)

/* The rules and the components are listed first, and expanded after: what libical looks up on the way (the start of a
   component, its time zone) moves the iterators it keeps in each component */
static void expand(icalcomponent *component) {
    int rules = icalcomponent_count_properties(component, ICAL_RRULE_PROPERTY);
    int children = icalcomponent_count_components(component, ICAL_ANY_COMPONENT);
    icalproperty **rule = calloc(rules + 1, sizeof *rule);
    icalcomponent **child = calloc(children + 1, sizeof *child);
    int n = 0;
    for (icalproperty *p = icalcomponent_get_first_property(component, ICAL_RRULE_PROPERTY); p && n < rules;
         p = icalcomponent_get_next_property(component, ICAL_RRULE_PROPERTY))
        rule[n++] = p;
    n = 0;
    for (icalcomponent *c = icalcomponent_get_first_component(component, ICAL_ANY_COMPONENT); c && n < children;
         c = icalcomponent_get_next_component(component, ICAL_ANY_COMPONENT))
        child[n++] = c;
    struct icaltimetype start = rules ? icalcomponent_get_dtstart(component) : icaltime_null_time();
    for (int r = 0; r < rules && !icaltime_is_null_time(start); r++) {
        icalrecur_iterator *it = icalrecur_iterator_new(icalproperty_get_rrule(rule[r]), start);
        if (!it) continue;
        for (int i = 0; i < 100; i++)
            if (icaltime_is_null_time(icalrecur_iterator_next(it))) break;
        icalrecur_iterator_free(it);
    }
    for (int c = 0; c < children; c++) expand(child[c]);
    free(rule);
    free(child);
}

static sigjmp_buf enough;

static void stop(int signal) {
    (void)signal;
    siglongjmp(enough, 1);
}

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    FILE *file = fopen(argv[1], "rb");
    if (!file) return 2;
    char *data = malloc(MAX_BYTES + 1);
    if (!data) return 2;
    size_t length = fread(data, 1, MAX_BYTES, file);
    fclose(file);
    data[length] = 0;

    icalerror_set_errors_are_fatal(0);
    icalcomponent *root = icalparser_parse_string(data);
    int status = 0;
    if (!root) {
        fprintf(stderr, "invalid iCalendar: nothing read\n");
        status = 1;
    } else if (icalcomponent_count_errors(root)) {
        fprintf(stderr, "invalid iCalendar: %d errors\n", icalcomponent_count_errors(root));
        status = 1;
    }
    if (root) {
        struct itimerval half = {{0, 0}, {0, 500000}};
        signal(SIGALRM, stop);
        if (sigsetjmp(enough, 1) == 0) {
            setitimer(ITIMER_REAL, &half, NULL);
            expand(root);
            setitimer(ITIMER_REAL, &(struct itimerval){{0, 0}, {0, 0}}, NULL);
            icalcomponent_free(root);
        }
    }
    free(data);
    return status;
}
