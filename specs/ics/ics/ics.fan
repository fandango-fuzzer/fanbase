# iCalendar (RFC 5545, with the calendar properties of RFC 7986): a
# VCALENDAR with PRODID and VERSION, the calendar properties (CALSCALE,
# METHOD, NAME, DESCRIPTION, URL, REFRESH-INTERVAL, SOURCE, COLOR,
# CONFERENCE, X-WR-TIMEZONE) and one or more components: VEVENT, VTODO,
# VJOURNAL, VFREEBUSY, and VTIMEZONE with STANDARD and DAYLIGHT
# observances; alarms (audio, display, email) in events and to-dos; every
# descriptive, relationship, recurrence, date-time and change-management
# property, ATTENDEE and ORGANIZER with their parameters, RRULE with every
# rule part (FREQ, UNTIL or COUNT, INTERVAL, BYSECOND to BYSETPOS, WKST),
# RDATE, EXDATE and FREEBUSY lists, and X- properties and parameters (a
# folded X- property among them). Every line ends in CRLF. Dates are of the
# years 1900 to 2199 and ones the calendar has, durations of up to 9,999
# weeks, days, hours, minutes or seconds, and an interval ends after it
# starts: the grammar makes them so (an interval starts before 2020 and
# ends after), with no constraint for Fandango to solve.
#
# Fandango draws the calendar as a draft (<calendar_draft>): a component,
# the calendar's own properties, and more components, each drawn on its own
# (a generator of its own), and calendar_text() writes the properties
# first. Fandango gives the first symbols of a rule the most room, and a
# component drawn on its own has the room of a whole calendar; for the
# same reason, the start and the recurrence of a component come first in
# it (their order does not matter in iCalendar).
#
# TODO:
# * Folding, non-ASCII text, IANA properties (which must be registered:
#   readers refuse names they do not know), dates far from today and the
#   other edges are in ics-boundary.
# * A TZID that names no VTIMEZONE of the file, and an UNTIL whose type is
#   not that of DTSTART, are not ruled out.

def component_text(component):
    return str(component)


def calendar_text(draft):
    """The calendar: its own properties, then its components, in the order
    Fandango drew them."""
    parts = [c for c in draft.children if c.is_non_terminal]
    head = ''.join(str(c) for c in parts if str(c.symbol) == '<calendar_head>')
    body = ''.join(str(c) for c in parts if str(c.symbol) != '<calendar_head>')
    return 'BEGIN:VCALENDAR\r\n' + head + body + 'END:VCALENDAR\r\n'


<start> ::= <icalendar>
<icalendar> ::= <calendar_text> := calendar_text(<calendar_draft>)
<calendar_text> ::= r'(?s).+'

# The draft: a component, the calendar's properties, more components
<calendar_draft> ::= <component_text> <calendar_head> <component_text>{0,3}
<component_text> ::= <component_raw> := component_text(<component>)
<component_raw> ::= r'(?s).+'
<calendar_head> ::= <prodid> <version> <calscale>? <method>? <calendar_name>? <calendar_description>? <calendar_timezone>? <calendar_url>? <refresh_interval>? <source>? <color>? <conference>? <calendar_extension>{0,2}

# Calendar properties
<prodid> ::= "PRODID:-//Fandango//RFC 5545 Calendar Generator//EN" <crlf>
<version> ::= "VERSION:2.0" <crlf>
<calscale> ::= "CALSCALE:GREGORIAN" <crlf>
<method> ::= "METHOD:" <method_token> <crlf>
<method_token> ::= "PUBLISH" | "REQUEST" | "REPLY" | "ADD" | "CANCEL" | "REFRESH" | "COUNTER" | "DECLINECOUNTER"
<calendar_name> ::= "NAME" <language_param>? ":" <text_nonempty> <crlf>
<calendar_description> ::= "DESCRIPTION" <language_param>? ":" <text_nonempty> <crlf>
<calendar_timezone> ::= "X-WR-TIMEZONE:" <tzid_value> <crlf>
<calendar_url> ::= "URL:" <uri> <crlf>
<refresh_interval> ::= "REFRESH-INTERVAL;VALUE=DURATION:" <duration> <crlf>
<source> ::= "SOURCE;VALUE=URI:" <uri> <crlf>
<color> ::= "COLOR:" <css_color> <crlf>
<conference> ::= "CONFERENCE;VALUE=URI" <feature_param>? <label_param>? ":" <uri> <crlf>
<calendar_extension> ::= <x_property>

# Top-level component families
<component> ::= <event> | <todo> | <journal> | <freebusy_component> | <timezone>

# VEVENT
# DTSTART always: RFC 5545 asks for it where the calendar has no METHOD
<event> ::= "BEGIN:VEVENT" <crlf> <dtstamp> <uid> <event_timing> <rrule_property>? <exdate>{0,2} <rdate>{0,2} <alarm>{0,2} <recurrence_id>? <summary>? <classification>? <created>? <description>? <geo>? <last_modified>? <location>? <organizer>? <priority>? <sequence>? <status_event>? <transparency>? <url_property>? <attach>{0,2} <attendee>{0,2} <categories>{0,2} <comment>{0,2} <contact>{0,2} <request_status>{0,2} <related_to>{0,2} <resources>{0,2} <event_extension>{0,2} "END:VEVENT" <crlf>
# DTEND after DTSTART, and of its value type
<event_timing> ::= <event_utc_interval> | <event_date_interval> | <event_local_interval> | <dtstart> <duration_property>?
<event_utc_interval> ::= "DTSTART:" <early_date_time_utc> <crlf> "DTEND:" <late_date_time_utc> <crlf>
<event_date_interval> ::= "DTSTART;VALUE=DATE:" <early_date> <crlf> "DTEND;VALUE=DATE:" <late_date> <crlf>
<event_local_interval> ::= "DTSTART:" <early_date> "T" <time> <crlf> "DTEND:" <late_date> "T" <time> <crlf>
<event_extension> ::= <x_property>

# VTODO
<todo> ::= "BEGIN:VTODO" <crlf> <dtstamp> <uid> <todo_timing> <rrule_property>? <exdate>{0,2} <rdate>{0,2} <alarm>{0,2} <recurrence_id>? <summary>? <classification>? <completed>? <created>? <description>? <geo>? <last_modified>? <location>? <organizer>? <percent_complete>? <priority>? <sequence>? <status_todo>? <url_property>? <attach>{0,2} <attendee>{0,2} <categories>{0,2} <comment>{0,2} <contact>{0,2} <request_status>{0,2} <related_to>{0,2} <resources>{0,2} <todo_extension>{0,2} "END:VTODO" <crlf>
# DUE after DTSTART, and of its value type
<todo_timing> ::= <todo_utc_interval> | <todo_date_interval> | <todo_local_interval> | <dtstart> <duration_property>? | <due>?
<todo_utc_interval> ::= "DTSTART:" <early_date_time_utc> <crlf> "DUE:" <late_date_time_utc> <crlf>
<todo_date_interval> ::= "DTSTART;VALUE=DATE:" <early_date> <crlf> "DUE;VALUE=DATE:" <late_date> <crlf>
<todo_local_interval> ::= "DTSTART:" <early_date> "T" <time> <crlf> "DUE:" <late_date> "T" <time> <crlf>
<todo_extension> ::= <x_property>

# VJOURNAL
<journal> ::= "BEGIN:VJOURNAL" <crlf> <dtstamp> <uid> <journal_timing> <recurrence_id>? <summary>? <classification>? <created>? <last_modified>? <organizer>? <sequence>? <status_journal>? <url_property>? <attach>{0,2} <attendee>{0,2} <categories>{0,2} <comment>{0,2} <contact>{0,2} <description>{0,2} <related_to>{0,2} <request_status>{0,2} <journal_extension>{0,2} "END:VJOURNAL" <crlf>
# A journal entry recurs only from a start
<journal_timing> ::= <dtstart> <rrule_property>? <exdate>{0,2} <rdate>{0,2} | ""
<journal_extension> ::= <x_property>

# VFREEBUSY
<freebusy_component> ::= "BEGIN:VFREEBUSY" <crlf> <dtstamp> <uid> <freebusy_window>? <contact>? <organizer>? <url_property>? <attendee>{0,2} <comment>{0,2} <freebusy_property>{0,2} <request_status>{0,2} <freebusy_extension>{0,2} "END:VFREEBUSY" <crlf>
<freebusy_window> ::= "DTSTART:" <early_date_time_utc> <crlf> "DTEND:" <late_date_time_utc> <crlf>
<freebusy_property> ::= "FREEBUSY" <fbtype_param>? ":" <period_list> <crlf>
<freebusy_extension> ::= <x_property>

# VTIMEZONE and observances
<timezone> ::= "BEGIN:VTIMEZONE" <crlf> <tzid_property> <last_modified>? <tzurl>? <timezone_extension>{0,2} <observance>{1,3} "END:VTIMEZONE" <crlf>
<tzid_property> ::= "TZID:" <tzid_value> <crlf>
<tzurl> ::= "TZURL:" <uri> <crlf>
<observance> ::= <standard> | <daylight>
<standard> ::= "BEGIN:STANDARD" <crlf> <observance_required> <observance_rrule>? <comment>{0,2} <observance_rdate>{0,2} <tzname>{0,2} <observance_extension>{0,2} "END:STANDARD" <crlf>
<daylight> ::= "BEGIN:DAYLIGHT" <crlf> <observance_required> <observance_rrule>? <comment>{0,2} <observance_rdate>{0,2} <tzname>{0,2} <observance_extension>{0,2} "END:DAYLIGHT" <crlf>
<observance_required> ::= <dtstart_local> <tzoffsetfrom> <tzoffsetto>
<dtstart_local> ::= "DTSTART:" <date_time_local> <crlf>
<tzoffsetfrom> ::= "TZOFFSETFROM:" <utc_offset> <crlf>
<tzoffsetto> ::= "TZOFFSETTO:" <utc_offset> <crlf>
# A time zone changes once a year, on a day of a month (the last Sunday of
# March), until a time in UTC (RFC 5545, 3.6.5)
<observance_rrule> ::= "RRULE:FREQ=YEARLY;BYMONTH=" r'[1-9]|1[0-2]' ";BYDAY=" r'(-1|[1-4])(SU|MO|TU|WE|TH|FR|SA)' <observance_until>? <crlf>
<observance_until> ::= ";UNTIL=" <date_time_utc>
# In a time zone, RDATE is always a local date and time (RFC 5545, 3.8.5.2)
<observance_rdate> ::= "RDATE:" <date_time_local> ("," <date_time_local>){0,3} <crlf>
<tzname> ::= "TZNAME:" <text_nonempty> <crlf>
# X- properties only: readers refuse unregistered IANA ones in a time zone
<timezone_extension> ::= <x_property>
<observance_extension> ::= <x_property>

# VALARM action-specific forms; REPEAT and DURATION occur together by construction.
<alarm> ::= <audio_alarm> | <display_alarm> | <email_alarm>
<audio_alarm> ::= "BEGIN:VALARM" <crlf> "ACTION:AUDIO" <crlf> <trigger> <repeat_pair>? <attach>? <alarm_extension>{0,2} "END:VALARM" <crlf>
<display_alarm> ::= "BEGIN:VALARM" <crlf> "ACTION:DISPLAY" <crlf> <trigger> <repeat_pair>? <description_required> <alarm_extension>{0,2} "END:VALARM" <crlf>
<email_alarm> ::= "BEGIN:VALARM" <crlf> "ACTION:EMAIL" <crlf> <trigger> <repeat_pair>? <description_required> <summary_required> <attendee>{1,3} <attach>{0,2} <alarm_extension>{0,2} "END:VALARM" <crlf>
<repeat_pair> ::= <duration_property> <repeat_property>
<repeat_property> ::= "REPEAT:" <positive_integer> <crlf>
<trigger> ::= "TRIGGER" <trigger_related_param>? ":" <signed_duration> <crlf> | "TRIGGER;VALUE=DATE-TIME:" <date_time_utc> <crlf>
<description_required> ::= "DESCRIPTION" <language_param>? ":" <text_nonempty> <crlf>
<summary_required> ::= "SUMMARY" <language_param>? ":" <text_nonempty> <crlf>
<alarm_extension> ::= <x_property>

# Date/time and recurrence properties
<dtstamp> ::= "DTSTAMP:" <date_time_utc> <crlf>
<uid> ::= "UID:" <uid_value> <crlf>
<dtstart> ::= "DTSTART;VALUE=DATE:" <date> <crlf> | "DTSTART" <tzid_param>? ":" <date_time> <crlf>
<due> ::= "DUE;VALUE=DATE:" <date> <crlf> | "DUE" <tzid_param>? ":" <date_time> <crlf>
<completed> ::= "COMPLETED:" <date_time_utc> <crlf>
<created> ::= "CREATED:" <date_time_utc> <crlf>
<last_modified> ::= "LAST-MODIFIED:" <date_time_utc> <crlf>
<recurrence_id> ::= "RECURRENCE-ID" <range_param>? ";VALUE=DATE:" <date> <crlf> | "RECURRENCE-ID" <range_param>? <tzid_param>? ":" <date_time> <crlf>
<duration_property> ::= "DURATION:" <duration> <crlf>
<exdate> ::= "EXDATE;VALUE=DATE:" <date_list> <crlf> | "EXDATE" <tzid_param>? ":" <date_time_list> <crlf>
<rdate> ::= "RDATE;VALUE=DATE:" <date_list> <crlf> | "RDATE" <tzid_param>? ":" <date_time_list> <crlf> | "RDATE;VALUE=PERIOD:" <period_list> <crlf>
# A recurrence rule with the parts that its frequency allows (RFC 5545,
# 3.3.10): BYWEEKNO only in YEARLY, no BYYEARDAY in DAILY, WEEKLY and
# MONTHLY, no BYMONTHDAY in WEEKLY, numbered days (the second Monday) only
# in MONTHLY and YEARLY and not with BYWEEKNO, BYSETPOS only with BYDAY
<rrule_property> ::= "RRULE:" <recur> <crlf>
<recur> ::= "FREQ=" <short_frequency> <rrule_common> <rrule_days>? <rrule_bymonthday>? <rrule_byyearday>? <rrule_bymonth>? <rrule_wkst>? \
          | "FREQ=DAILY" <rrule_common> <rrule_days>? <rrule_bymonthday>? <rrule_bymonth>? <rrule_wkst>? \
          | "FREQ=WEEKLY" <rrule_common> <rrule_days>? <rrule_bymonth>? <rrule_wkst>? \
          | "FREQ=MONTHLY" <rrule_common> <rrule_month_days>? <rrule_bymonthday>? <rrule_bymonth>? <rrule_wkst>? \
          | "FREQ=YEARLY" <rrule_common> <rrule_year_days>? <rrule_bymonthday>? <rrule_byyearday>? <rrule_bymonth>? <rrule_wkst>? \
          | "FREQ=YEARLY" <rrule_common> <rrule_byweekno> <rrule_days>? <rrule_bymonthday>? <rrule_byyearday>? <rrule_bymonth>? <rrule_wkst>?
<short_frequency> ::= "SECONDLY" | "MINUTELY" | "HOURLY"
<rrule_common> ::= <rrule_end>? <rrule_interval>? <rrule_bysecond>? <rrule_byminute>? <rrule_byhour>?
<rrule_days> ::= ";BYDAY=" <weekday_list> <rrule_bysetpos>?
<rrule_month_days> ::= ";BYDAY=" <month_weekday_list> <rrule_bysetpos>?
<rrule_year_days> ::= ";BYDAY=" <weekday_number_list> <rrule_bysetpos>?
<rrule_end> ::= ";UNTIL=" <date_or_utc_datetime> | ";COUNT=" <positive_integer>
# Intervals of 1 to 999 (some readers keep one in 16 bits)
<rrule_interval> ::= ";INTERVAL=" r'[1-9][0-9]{0,2}'
<rrule_bysecond> ::= ";BYSECOND=" <second_number_list>
<rrule_byminute> ::= ";BYMINUTE=" <minute_number_list>
<rrule_byhour> ::= ";BYHOUR=" <hour_number_list>
<rrule_bymonthday> ::= ";BYMONTHDAY=" <monthday_number_list>
<rrule_byyearday> ::= ";BYYEARDAY=" <yearday_number_list>
<rrule_byweekno> ::= ";BYWEEKNO=" <weekno_number_list>
<rrule_bymonth> ::= ";BYMONTH=" <month_number_list>
<rrule_bysetpos> ::= ";BYSETPOS=" <setpos_number_list>
<rrule_wkst> ::= ";WKST=" <weekday>

# Descriptive and classification properties
<attach> ::= "ATTACH:" <uri> <crlf> | "ATTACH;ENCODING=BASE64;VALUE=BINARY" <fmttype_param>? ":" <base64_data> <crlf>
<categories> ::= "CATEGORIES" <language_param>? ":" <text_list> <crlf>
<classification> ::= "CLASS:PUBLIC" <crlf> | "CLASS:PRIVATE" <crlf> | "CLASS:CONFIDENTIAL" <crlf> | "CLASS:" <iana_token> <crlf> | "CLASS:" <x_name> <crlf>
<comment> ::= "COMMENT" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf>
<description> ::= "DESCRIPTION" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf>
<geo> ::= "GEO:" <latitude> ";" <longitude> <crlf>
<location> ::= "LOCATION" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf>
<percent_complete> ::= "PERCENT-COMPLETE:" <percent_value> <crlf>
<priority> ::= "PRIORITY:" <priority_value> <crlf>
<resources> ::= "RESOURCES" <altrep_param>? <language_param>? ":" <text_list> <crlf>
<status_event> ::= "STATUS:TENTATIVE" <crlf> | "STATUS:CONFIRMED" <crlf> | "STATUS:CANCELLED" <crlf>
<status_todo> ::= "STATUS:NEEDS-ACTION" <crlf> | "STATUS:COMPLETED" <crlf> | "STATUS:IN-PROCESS" <crlf> | "STATUS:CANCELLED" <crlf>
<status_journal> ::= "STATUS:DRAFT" <crlf> | "STATUS:FINAL" <crlf> | "STATUS:CANCELLED" <crlf>
<summary> ::= "SUMMARY" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf>

# Relationship, change-management, and miscellaneous properties
<contact> ::= "CONTACT" <altrep_param>? <language_param>? ":" <text_nonempty> <crlf>
<related_to> ::= "RELATED-TO" <reltype_param>? ":" <uid_value> <crlf>
<url_property> ::= "URL:" <uri> <crlf>
<sequence> ::= "SEQUENCE:" <nonnegative_integer> <crlf>
<request_status> ::= "REQUEST-STATUS" <language_param>? ":" <statcode> ";" <text_nonempty> (";" <text_nonempty>)? <crlf>
<transparency> ::= "TRANSP:OPAQUE" <crlf> | "TRANSP:TRANSPARENT" <crlf>

# Scheduling properties and parameters
<attendee> ::= "ATTENDEE" <cutype_param>? <member_param>? <role_param>? <partstat_param>? <rsvp_param>? <delegated_to_param>? <delegated_from_param>? <sent_by_param>? <cn_param>? <dir_param>? <language_param>? ":" <cal_address> <crlf>
<organizer> ::= "ORGANIZER" <cn_param>? <dir_param>? <sent_by_param>? <language_param>? ":" <cal_address> <crlf>
<altrep_param> ::= ";ALTREP=\"" <uri> "\""
<cn_param> ::= ";CN=\"" <param_text> "\""
<cutype_param> ::= ";CUTYPE=" <cutype>
<delegated_from_param> ::= ";DELEGATED-FROM=\"" <cal_address_list> "\""
<delegated_to_param> ::= ";DELEGATED-TO=\"" <cal_address_list> "\""
<dir_param> ::= ";DIR=\"" <uri> "\""
<fmttype_param> ::= ";FMTTYPE=" <media_type>
<fbtype_param> ::= ";FBTYPE=" <fbtype>
<language_param> ::= ";LANGUAGE=" <language_tag>
<member_param> ::= ";MEMBER=\"" <cal_address_list> "\""
<partstat_param> ::= ";PARTSTAT=" <participation_status>
<range_param> ::= ";RANGE=THISANDFUTURE"
<related_param> ::= ";RELATED=" ("START" | "END")
<reltype_param> ::= ";RELTYPE=" ("PARENT" | "CHILD" | "SIBLING" | <iana_token> | <x_name>)
<role_param> ::= ";ROLE=" <role>
<rsvp_param> ::= ";RSVP=" <boolean>
<sent_by_param> ::= ";SENT-BY=\"" <cal_address> "\""
<tzid_param> ::= ";TZID=" <tzid_value>
<trigger_related_param> ::= <related_param>
<feature_param> ::= ";FEATURE=" <feature_list>
<label_param> ::= ";LABEL=\"" <param_text> "\""
<cutype> ::= "INDIVIDUAL" | "GROUP" | "RESOURCE" | "ROOM" | "UNKNOWN" | <x_name>
<role> ::= "CHAIR" | "REQ-PARTICIPANT" | "OPT-PARTICIPANT" | "NON-PARTICIPANT" | <x_name>
<participation_status> ::= "NEEDS-ACTION" | "ACCEPTED" | "DECLINED" | "TENTATIVE" | "DELEGATED" | "COMPLETED" | "IN-PROCESS" | <x_name>
<fbtype> ::= "FREE" | "BUSY" | "BUSY-UNAVAILABLE" | "BUSY-TENTATIVE" | <x_name>
<feature_list> ::= <feature> ("," <feature>){0,3}
<feature> ::= "AUDIO" | "CHAT" | "FEED" | "MODERATOR" | "PHONE" | "SCREEN" | "VIDEO" | <x_name>

# Extension content lines and parameters
<x_property> ::= <x_name> <extension_param>{0,2} ":" <extension_value> <crlf> | <x_name> ":" <extension_value> <crlf> " " <extension_value> <crlf>
<iana_property> ::= <iana_token> <extension_param>{0,2} ":" <extension_value> <crlf>
<extension_param> ::= ";" (<iana_token> | <x_name>) "=" <param_value_list>
<param_value_list> ::= <param_value> ("," <param_value>){0,3}
<param_value> ::= <param_text> | "\"" <param_text> "\""

# Lexical and typed value productions
<crlf> ::= "\r\n"
<date_or_utc_datetime> ::= <date> | <date_time_utc>
<date_time> ::= <date_time_local> | <date_time_utc>
<date_time_local> ::= <date> "T" <time>
<date_time_utc> ::= <date> "T" <time> "Z"
# A day that its month has, and February 29 in leap years only; one pattern
# each, so that a date costs Fandango one symbol
<date> ::= r'(19|20|21)[0-9]{2}(0[13578]|1[02])(0[1-9]|[12][0-9]|3[01])' | r'(19|20|21)[0-9]{2}(0[469]|11)(0[1-9]|[12][0-9]|30)' \
         | r'(19|20|21)[0-9]{2}02(0[1-9]|1[0-9]|2[0-8])|((19|20|21)(0[48]|[2468][048]|[13579][26])|2000)0229'
# The two ends of an interval: one before 2020, one after
<early_date_time_utc> ::= <early_date> "T" <time> "Z"
<late_date_time_utc> ::= <late_date> "T" <time> "Z"
<early_date> ::= r'(19[0-9]{2}|20[01][0-9])((0[13578]|1[02])(0[1-9]|[12][0-9]|3[01])|(0[469]|11)(0[1-9]|[12][0-9]|30)|02(0[1-9]|1[0-9]|2[0-8]))'
<late_date> ::= r'(20[2-9][0-9]|21[0-9]{2})((0[13578]|1[02])(0[1-9]|[12][0-9]|3[01])|(0[469]|11)(0[1-9]|[12][0-9]|30)|02(0[1-9]|1[0-9]|2[0-8]))'
<time> ::= r'([01][0-9]|2[0-3])[0-5][0-9][0-5][0-9]'
# Any offset but -0000 and -000000, which RFC 5545 rules out
<utc_offset> ::= r'\+(0[0-9]|1[0-9]|2[0-3])[0-5][0-9]([0-5][0-9])?' | r'-(0[1-9]|1[0-9]|2[0-3])[0-5][0-9]([0-5][0-9])?' \
               | r'-00(0[1-9]|[1-5][0-9])([0-5][0-9])?' | r'-0000(0[1-9]|[1-5][0-9])'
<duration> ::= <duration_week> | <duration_daytime>
<signed_duration> ::= ("+" | "-")? <duration>
<duration_week> ::= "P" <duration_number> "W"
<duration_daytime> ::= "P" <duration_number> "D" ("T" <duration_time>)? | "PT" <duration_time>
<duration_time> ::= (<duration_number> "H")? (<duration_number> "M")? <duration_number> "S" | (<duration_number> "H")? <duration_number> "M"
<duration_number> ::= r'[1-9][0-9]{0,3}'
<period_list> ::= <period> ("," <period>){0,3}
<period> ::= <period_utc_interval> | <date_time_utc> "/" <duration>
<period_utc_interval> ::= <early_date_time_utc> "/" <late_date_time_utc>
<date_list> ::= <date> ("," <date>){0,3}
<date_time_list> ::= <date_time> ("," <date_time>){0,3}
<text_list> ::= <text_nonempty> ("," <text_nonempty>){0,3}
<text_nonempty> ::= <text_atom>{1,6}
# Text in runs of up to 12 characters, and escapes between them
<text_atom> ::= r'[A-Za-z0-9 !#$%&()*+\-./:=?@\[\]^_`{|}~]{1,12}' | "\\\\" | "\\," | "\\;" | "\\n" | "\\N"
<param_text> ::= r'[A-Za-z0-9 !#$%&()*+\-./:<=>?@\[\]^_`{|}~]{1,20}'
<extension_value> ::= r'[A-Za-z0-9 !#$%&()*+,\-./:;<=>?@\[\]^_`{|}~]{1,30}'
<uri> ::= <uri_scheme> ":" <uri_body>
<uri_scheme> ::= "http" | "https" | "mailto" | "ftp" | "urn" | "tel"
<uri_body> ::= r'[A-Za-z0-9!$&()*+,\-./:;=?@_~]{1,30}'
<cal_address> ::= "mailto:" <email_local> "@" <domain>
<cal_address_list> ::= <cal_address> ("," <cal_address>){0,3}
<email_local> ::= r'[A-Za-z0-9][A-Za-z0-9._+-]{0,15}'
<domain> ::= <domain_label> ("." <domain_label>){1,3}
<domain_label> ::= r'[A-Za-z0-9][A-Za-z0-9-]{0,10}'
<uid_value> ::= r'[A-Za-z0-9._+-]{1,20}' "@" <domain>
<tzid_value> ::= ("/" <tzid_segment>)? <tzid_segment> ("/" <tzid_segment>){0,3}
<tzid_segment> ::= r'[A-Za-z][A-Za-z0-9_+-]{0,15}'
<language_tag> ::= r'[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}'
<media_type> ::= <iana_token> "/" <iana_token>
<base64_data> ::= <base64_quad>{1,8}
<base64_quad> ::= r'[A-Za-z0-9+/]{4}'
<boolean> ::= "TRUE" | "FALSE"
# RFC 7986: a name of the CSS3 colours
<css_color> ::= "aliceblue" | "black" | "crimson" | "darkorange" | "gold" | "lightseagreen" | "mediumorchid" | "navy" \
              | "olivedrab" | "tomato" | "turquoise" | "white" | "yellowgreen"
<latitude> ::= r'[+-]?([0-9]|[1-8][0-9]|90)'
<longitude> ::= r'[+-]?([0-9]|[1-9][0-9]|1[0-7][0-9]|180)'
<percent_value> ::= r'[0-9]|[1-9][0-9]|100'
<priority_value> ::= r'[0-9]'
<positive_integer> ::= r'[1-9][0-9]{0,5}'
<nonnegative_integer> ::= r'0|[1-9][0-9]{0,5}'
# The codes of RFC 5546
<statcode> ::= r'2\.([0-9]|1[01])|3\.([0-9]|1[0-4])|4\.0|5\.[0-3]'
<iana_token> ::= r'[A-Z][A-Z0-9-]{1,15}'
<x_name> ::= "X-" r'[A-Z0-9][A-Z0-9-]{0,14}'

# Bounded recurrence-list values, of one to five numbers (one pattern each)
<second_number_list> ::= r'([0-9]|[1-5][0-9]|60)(,([0-9]|[1-5][0-9]|60)){0,4}'
<minute_number_list> ::= r'([0-9]|[1-5][0-9])(,([0-9]|[1-5][0-9])){0,4}'
<hour_number_list> ::= r'([0-9]|1[0-9]|2[0-3])(,([0-9]|1[0-9]|2[0-3])){0,4}'
<weekday_number_list> ::= r'([+-]?([1-9]|[1-4][0-9]|5[0-3]))?(MO|TU|WE|TH|FR|SA|SU)(,([+-]?([1-9]|[1-4][0-9]|5[0-3]))?(MO|TU|WE|TH|FR|SA|SU)){0,4}'
<weekday> ::= "MO" | "TU" | "WE" | "TH" | "FR" | "SA" | "SU"
<weekday_list> ::= r'(MO|TU|WE|TH|FR|SA|SU)(,(MO|TU|WE|TH|FR|SA|SU)){0,4}'
<month_weekday_list> ::= r'([+-]?[1-5])?(MO|TU|WE|TH|FR|SA|SU)(,([+-]?[1-5])?(MO|TU|WE|TH|FR|SA|SU)){0,4}'
<monthday_number_list> ::= r'[+-]?([1-9]|[12][0-9]|3[01])(,[+-]?([1-9]|[12][0-9]|3[01])){0,4}'
<yearday_number_list> ::= r'[+-]?([1-9]|[1-9][0-9]|[12][0-9]{2}|3[0-5][0-9]|36[0-6])(,[+-]?([1-9]|[1-9][0-9]|[12][0-9]{2}|3[0-5][0-9]|36[0-6])){0,4}'
<weekno_number_list> ::= r'[+-]?([1-9]|[1-4][0-9]|5[0-3])(,[+-]?([1-9]|[1-4][0-9]|5[0-3])){0,4}'
<month_number_list> ::= r'([1-9]|1[0-2])(,([1-9]|1[0-2])){0,4}'
<setpos_number_list> ::= r'[+-]?([1-9]|[1-9][0-9]|[12][0-9]{2}|3[0-5][0-9]|36[0-6])(,[+-]?([1-9]|[1-9][0-9]|[12][0-9]{2}|3[0-5][0-9]|36[0-6])){0,4}'
