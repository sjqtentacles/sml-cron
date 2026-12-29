(* cron.sig

   A parser and schedule calculator for standard 5-field cron expressions,
   built on the vendored `sml-datetime` for all calendar arithmetic.

   A cron expression has five whitespace-separated fields:

       minute  hour  day-of-month  month  day-of-week
        0-59   0-23      1-31       1-12      0-6        (0 = Sunday)

   Each field is one of:
     *          every value in the field's range
     a          a single value
     a-b        the inclusive range a..b
     a,b,c      a list of values/ranges/steps (comma-separated)
     */n        every n-th value across the whole range (step n from the min)
     a-b/n      every n-th value within the range a..b
     a/n        every n-th value from a to the field maximum (a-max/n)

   This module never reads a clock: the reference instant ("now") is always
   supplied by the caller as a `DateTime.datetime`. Everything is pure,
   deterministic, I/O-free, and timezone-free (datetimes are treated as plain
   wall-clock instants, exactly as `sml-datetime` stores them).

   FIRING INSTANTS. Cron fires at the start of a minute, so a "firing time" is
   a `datetime` whose second and nano are both 0. `matches` only holds for such
   minute-aligned instants; `next`/`prev` only ever return minute-aligned
   instants.

   DAY-OF-MONTH vs DAY-OF-WEEK. Following Vixie cron: when NEITHER the
   day-of-month nor the day-of-week field begins with `*`, a day matches if it
   satisfies EITHER field (union). When one of them begins with `*`, a day must
   satisfy both; a plain `*` always holds, so then only the other field
   constrains the day, while `0 0 */2 * 1` means Mondays on odd days of the
   month.

   BOUNDED SEARCH. Some schedules can never fire (e.g. `0 0 30 2 *`, Feb 30).
   `next`/`prev` cap the search horizon at 41 years, one more than the longest
   gap a schedule can have (Feb 29 on a given weekday, `0 0 29 2 */7`, across
   2100); if no firing instant is found within it they raise `Unsatisfiable`. *)

signature CRON =
sig
  type datetime = DateTime.datetime

  (* A parsed cron schedule. Opaque. *)
  type expr

  (* Raised by `next`/`prev` when no firing instant exists within the bounded
     search horizon (see BOUNDED SEARCH). *)
  exception Unsatisfiable

  (* Parse a 5-field cron expression. Returns NONE on any malformed input
     (wrong field count, out-of-range values, bad step/range syntax, etc.).
     Numeric fields are bounded to the signed 32-bit range, so an oversized
     field yields NONE rather than overflowing the default `int`.
     Fields are separated by runs of spaces and/or tabs; leading and trailing
     whitespace is ignored. *)
  val parse : string -> expr option

  (* Does the given instant satisfy the schedule? Only minute-aligned instants
     (second = 0, nano = 0) can match. *)
  val matches : expr -> datetime -> bool

  (* The first firing instant strictly after the given instant. Raises
     `Unsatisfiable` if none occurs within the search horizon. *)
  val next : expr -> datetime -> datetime

  (* The last firing instant strictly before the given instant. Raises
     `Unsatisfiable` if none occurs within the search horizon. *)
  val prev : expr -> datetime -> datetime

  (* `nextN e t n` is the next `n` firing instants strictly after `t`, in
     strictly ascending order. Returns the empty list for n <= 0. Raises
     `Unsatisfiable` if fewer than `n` firings occur within the horizon. *)
  val nextN : expr -> datetime -> int -> datetime list
end
