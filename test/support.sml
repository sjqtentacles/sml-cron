(* support.sml -- shared helpers for the sml-cron tests.

   Cron firing instants are exact `DateTime.datetime` values, so the suites
   compare them via epoch seconds (an exact integer) rather than via the
   compiler's record/real printing, which differs between MLton and Poly/ML. *)

structure Support =
struct
  structure D = DateTime

  (* Build a minute-aligned datetime (seconds/nanos = 0). *)
  fun dt (y, mo, d, h, mi) : D.datetime =
    { date = { year = y, month = mo, day = d },
      time = { hour = h, minute = mi, second = 0, nano = 0 } }

  (* Build a datetime with explicit seconds (for testing non-aligned instants). *)
  fun dts (y, mo, d, h, mi, s) : D.datetime =
    { date = { year = y, month = mo, day = d },
      time = { hour = h, minute = mi, second = s, nano = 0 } }

  (* Build a datetime with explicit seconds and nanoseconds. *)
  fun dtn (y, mo, d, h, mi, s, n) : D.datetime =
    { date = { year = y, month = mo, day = d },
      time = { hour = h, minute = mi, second = s, nano = n } }

  (* Exact integer identity for comparisons. *)
  fun epoch (x : D.datetime) = D.toEpochSecond x

  fun sameDt (a, b) = epoch a = epoch b

  fun dtToString (x : D.datetime) = D.formatDateTimeISO x

  fun checkDt name (expected, actual) =
    if epoch expected = epoch actual then Harness.check name true
    else ( Harness.check name false
         ; print ("       expected " ^ dtToString expected
                  ^ " got " ^ dtToString actual ^ "\n") )

  fun parseOrDie s =
    case Cron.parse s of
      SOME e => e
    | NONE => raise Fail ("expected to parse: " ^ s)
end
