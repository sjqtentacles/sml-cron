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
    in
      ()
    end
end
