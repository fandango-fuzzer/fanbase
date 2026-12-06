# iCalendar at the edges, besides what ics makes: lines folded once or
# twice, with a space or a tab, and lines of 100 to 400 characters left
# unfolded; text with Latin-1 letters, CJK and a character of four UTF-8
# bytes; IANA properties (names that readers may not know) in every
# component; TZNAME in a language; X- components; an event with its
# names in lowercase (names are case-insensitive); GEO with decimals;
# recurrence rules that readers seldom see (February 29, the last weekday
# of a month, week 53 and -53, year days -366 and 366, month days -31,
# second 60, the 20th Monday of a year, UNTIL in the year 9999); quoted
# parameter values with colons, semicolons and commas; X- properties of
# every value type; and a leap second (23:59:60) in a DATE-TIME.
#
# TODO:
# * Line ends other than CRLF, a calendar of no components, and lines
#   folded inside a character of several bytes are left out: RFC 5545
#   forbids them, and readers differ on them.

include("ics/ics.fan")

# IANA properties (names that readers may not know)
<timezone_extension> ::= <x_property> | <iana_property>
<observance_extension> ::= <x_property> | <iana_property>
<event_extension> ::= <x_property> | <iana_property>
<todo_extension> ::= <x_property> | <iana_property>
<journal_extension> ::= <x_property> | <iana_property>
<freebusy_extension> ::= <x_property> | <iana_property>
<alarm_extension> ::= <x_property> | <iana_property>
# The components of ics, and then (not instead, nor as a choice: Fandango picks
# among alternatives too unevenly for that) an X- component and an event in
# lowercase, starting on February 29, with a recurrence rule that readers
# seldom see and GEO with decimals
<calendar_draft> ::= <component_text> <calendar_head> <component_text>{0,3} <x_component> <lower_event>
<x_component> ::= "BEGIN:X-FANDANGO" <crlf> <x_property>{1,3} "END:X-FANDANGO" <crlf> \
                | "BEGIN:X-ACME-NOTE" <crlf> <dtstamp> <x_property>{0,2} "END:X-ACME-NOTE" <crlf>
<lower_event> ::= "begin:vevent" <crlf> "dtstamp:" <date_time_utc> <crlf> "uid:" <uid_value> <crlf> \
                  "dtstart:20240229T090000Z" <crlf> <hard_rrule> <crlf> "geo:" <geo_float> ";" <geo_float> <crlf> \
                  "summary:" <text_nonempty> <crlf> "end:vevent" <crlf>
<text_atom> ::= r'[A-Za-z0-9 !#$%&()*+\-./:=?@\[\]^_`{|}~]{1,12}' | "\\\\" | "\\," | "\;" | "\\n" | "\\N" \
              | r'[à-ÿ一-丐]{1,4}' | "\U0001F600"
<description> ::= "DESCRIPTION" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf> \
                | "DESCRIPTION:" <text_nonempty> <crlf> " " <text_nonempty> <crlf> \
                | "DESCRIPTION:" <text_nonempty> <crlf> "\t" <text_nonempty> <crlf> " " <text_nonempty> <crlf>
<summary> ::= "SUMMARY" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf> \
            | "SUMMARY:" <text_nonempty> <crlf> " " <text_nonempty> <crlf>
<location> ::= "LOCATION" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf> \
             | "LOCATION:" <text_nonempty> <crlf> "\t" <text_nonempty> <crlf>
<calendar_extension> ::= <x_property> | <iana_property> | <long_line> | <leap_line>
# TZNAME in a language (which some readers do not take)
<tzname> ::= "TZNAME" <language_param>? ":" <text_nonempty> <crlf>
<long_line> ::= "X-LONG-LINE:" r'[A-Za-z0-9 ]{100,400}' <crlf>
<leap_line> ::= "X-LEAP-SECOND;VALUE=DATE-TIME:" <date> "T235960Z" <crlf>
<geo> ::= "GEO:" <latitude> ";" <longitude> <crlf> | "GEO:" <geo_float> ";" <geo_float> <crlf>
<geo_float> ::= r'[+-]?(90\.0{1,6}|[1-8]?[0-9]\.[0-9]{1,6})'
<rrule_property> ::= "RRULE:" <recur> <crlf> | <hard_rrule> <crlf>
<hard_rrule> ::= "RRULE:FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29;COUNT=10" \
               | "RRULE:FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1" \
               | "RRULE:FREQ=YEARLY;BYWEEKNO=53,-53;BYDAY=MO;WKST=SU" \
               | "RRULE:FREQ=YEARLY;BYYEARDAY=-366,1,366;UNTIL=99991231T235959Z" \
               | "RRULE:FREQ=MONTHLY;BYMONTHDAY=-31,31;INTERVAL=18" \
               | "RRULE:FREQ=SECONDLY;BYSECOND=60;COUNT=3" \
               | "RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=TU,TH;WKST=SU;UNTIL=19971224T000000Z" \
               | "RRULE:FREQ=YEARLY;BYDAY=20MO" | "RRULE:FREQ=YEARLY;BYDAY=-53SU"
<param_value> ::= <param_text> | "\"" <param_text> "\"" | "\"" r'[A-Za-z0-9:;, ]{1,20}' "\""
<x_property> ::= <x_name> <extension_param>{0,2} ":" <extension_value> <crlf> \
               | <x_name> ":" <extension_value> <crlf> " " <extension_value> <crlf> \
               | <x_name> ";VALUE=FLOAT:" <geo_float> <crlf> | <x_name> ";VALUE=INTEGER:" r'-?[1-9][0-9]{0,9}' <crlf> \
               | <x_name> ";VALUE=BOOLEAN:" <boolean> <crlf> | <x_name> ";VALUE=DURATION:" <signed_duration> <crlf> \
               | <x_name> ";VALUE=UTC-OFFSET:" <utc_offset> <crlf> | <x_name> ";VALUE=PERIOD:" <period> <crlf> \
               | <x_name> ";VALUE=URI:" <uri> <crlf> | <x_name> ";VALUE=DATE:" <date> <crlf>
