(* demo.sml

   A tour of `sml-cron`: parse a few standard cron expressions and, relative to
   a caller-supplied instant (this library never reads a clock), compute the
   upcoming firing times using the vendored `sml-datetime` for all calendar
   arithmetic.

   Output is byte-identical across MLton and Poly/ML (ISO-8601 formatting via
   sml-datetime, deterministic ordering).

   Build and run with `make example`. *)

structure C = Cron
structure D = DateTime

fun line s = print (s ^ "\n")

fun fmt (x : D.datetime) = D.formatDateTimeISO x

(* A fixed reference instant -- "now" is always an input. *)
val now : D.datetime =
  { date = { year = 2024, month = 6, day = 15 },
    time = { hour = 13, minute = 37, second = 0, nano = 0 } }

fun showSchedule (label, exprStr) =
  ( line ("Schedule: " ^ exprStr ^ "   (" ^ label ^ ")")
  ; case C.parse exprStr of
      NONE => line "  (does not parse)"
    | SOME e =>
        let
          val upcoming = (C.nextN e now 3) handle C.Unsatisfiable => []
        in
          case upcoming of
            [] => line "  (no firing within the search horizon)"
          | xs => List.app (fn t => line ("  -> " ^ fmt t)) xs
        end
  ; line "" )

val () = line "=== sml-cron demo ============================================="
val () = line ""
val () = line ("Reference instant (\"now\", supplied by caller): " ^ fmt now)
val () = line "Built on the vendored sml-datetime for all calendar arithmetic."
val () = line ""

val () = showSchedule ("every minute", "* * * * *")
val () = showSchedule ("every 15 minutes", "*/15 * * * *")
val () = showSchedule ("weekdays at 09:00", "0 9 * * 1-5")
val () = showSchedule ("first of every month at midnight", "0 0 1 * *")
val () = showSchedule ("New Year's Eve, last minute", "59 23 31 12 *")
val () = showSchedule ("leap day at midnight", "0 0 29 2 *")
val () = showSchedule ("impossible (Feb 30)", "0 0 30 2 *")

val () =
  let
    val e = C.parse "0 9 * * 1-5"
  in
    case e of
      SOME sched =>
        ( line "Previous weekday-09:00 firing strictly before now:"
        ; line ("  <- " ^ fmt (C.prev sched now))
        ; line "" )
    | NONE => ()
  end

val () = line "==============================================================="
