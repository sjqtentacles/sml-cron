(* test_bounds.sml -- bounded search: impossible schedules terminate by raising
   `Unsatisfiable` rather than scanning forever. *)

structure BoundsTests =
struct
  open Support
  structure C = Cron

  fun raisesUnsat thunk =
    (ignore (thunk ()); false) handle C.Unsatisfiable => true | _ => false

  fun run () =
    let
      val () = Harness.section "bounds: impossible schedule (0 0 30 2 *)"
      (* February never has 30 days, so this can never fire. *)
      val feb30 = parseOrDie "0 0 30 2 *"
      val () = Harness.checkBool "next raises Unsatisfiable"
                 (true, raisesUnsat (fn () => C.next feb30 (dt (2024, 1, 1, 0, 0))))
      val () = Harness.checkBool "prev raises Unsatisfiable"
                 (true, raisesUnsat (fn () => C.prev feb30 (dt (2024, 1, 1, 0, 0))))
      val () = Harness.checkBool "nextN raises Unsatisfiable"
                 (true, raisesUnsat (fn () => C.nextN feb30 (dt (2024, 1, 1, 0, 0)) 1))
      val () = Harness.checkBool "feb30 matches nothing"
                 (false, C.matches feb30 (dt (2024, 2, 29, 0, 0)))

      val () = Harness.section "bounds: another impossible one (0 0 31 4 *)"
      (* April has only 30 days. *)
      val apr31 = parseOrDie "0 0 31 4 *"
      val () = Harness.checkBool "next raises Unsatisfiable"
                 (true, raisesUnsat (fn () => C.next apr31 (dt (2024, 1, 1, 0, 0))))

      val () = Harness.section "bounds: rare-but-possible schedule still found (0 0 29 2 *)"
      (* Feb 29 only on leap years -- within horizon, must still be found. *)
      val leap = parseOrDie "0 0 29 2 *"
      val () = Harness.checkBool "leap-day next does not raise"
                 (false, raisesUnsat (fn () => C.next leap (dt (2025, 3, 1, 0, 0))))
      val () = checkDt "next leap day after 2025 is 2028-02-29"
                 (dt (2028, 2, 29, 0, 0), C.next leap (dt (2025, 3, 1, 0, 0)))

      val () = Harness.section "bounds: Feb 29 on a Sunday (0 0 29 2 */7)"
      (* `*/7` is Sunday only and, beginning with `*`, intersects with the 29th.
         Leap-day Sundays: 2004, 2032, 2060, 2088, then 2128 (2100 is not a
         leap year), the longest gap any schedule has. *)
      val leapSun = parseOrDie "0 0 29 2 */7"
      fun found f = SOME (f ()) handle C.Unsatisfiable => NONE
      fun checkFound name (want, f) =
        case found f of
          SOME got => checkDt name (want, got)
        | NONE => Harness.check name false
      val () = checkFound "next across 28 years"
                 (dt (2032, 2, 29, 0, 0), fn () => C.next leapSun (dt (2004, 2, 29, 0, 0)))
      val () = checkFound "prev across 28 years"
                 (dt (2004, 2, 29, 0, 0), fn () => C.prev leapSun (dt (2032, 2, 29, 0, 0)))
      val () = checkFound "next across 40 years"
                 (dt (2128, 2, 29, 0, 0), fn () => C.next leapSun (dt (2088, 2, 29, 0, 0)))
      val () = checkFound "prev across 40 years"
                 (dt (2088, 2, 29, 0, 0), fn () => C.prev leapSun (dt (2128, 2, 29, 0, 0)))

      val () = Harness.section "bounds: skipping days lands on the right minute"
      val late = parseOrDie "58 23 1 1 *"
      val () = checkDt "next from the middle of a day that cannot match"
                 (dt (2025, 1, 1, 23, 58), C.next late (dts (2024, 7, 4, 13, 37, 20)))
      val () = checkDt "prev from the middle of a day that cannot match"
                 (dt (2024, 1, 1, 23, 58), C.prev late (dts (2024, 7, 4, 13, 37, 20)))
      val () = checkDt "prev before 1970"
                 (dt (1968, 1, 1, 23, 58), C.prev late (dt (1968, 7, 4, 0, 0)))
    in
      ()
    end
end
