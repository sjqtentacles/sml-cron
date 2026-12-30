(* test_prev.sml -- `prev` across rollovers (strictly before). *)

structure PrevTests =
struct
  open Support
  structure C = Cron

  fun run () =
    let
      val () = Harness.section "prev: every minute steps back one minute"
      val every = parseOrDie "* * * * *"
      val () = checkDt "previous minute" (dt (2024, 6, 15, 9, 0), C.prev every (dt (2024, 6, 15, 9, 1)))
      val () = checkDt "from mid-minute -> the containing whole minute"
                 (dt (2024, 6, 15, 9, 0), C.prev every (dts (2024, 6, 15, 9, 0, 30)))

      val () = Harness.section "prev: hour rollunder (*/15)"
      val q = parseOrDie "*/15 * * * *"
      val () = checkDt "09:15 -> 09:00" (dt (2024, 6, 15, 9, 0), C.prev q (dt (2024, 6, 15, 9, 15)))
      val () = checkDt "10:00 -> 09:45" (dt (2024, 6, 15, 9, 45), C.prev q (dt (2024, 6, 15, 10, 0)))
      val () = checkDt "10:07 -> 10:00" (dt (2024, 6, 15, 10, 0), C.prev q (dt (2024, 6, 15, 10, 7)))

      val () = Harness.section "prev: month rollunder (0 0 1 * *)"
      val first = parseOrDie "0 0 1 * *"
      val () = checkDt "mid-month -> 1st this month"
                 (dt (2024, 6, 1, 0, 0), C.prev first (dt (2024, 6, 15, 12, 0)))
      val () = checkDt "1st -> 1st previous month"
                 (dt (2024, 5, 1, 0, 0), C.prev first (dt (2024, 6, 1, 0, 0)))

      val () = Harness.section "prev: year rollunder"
      val () = checkDt "Jan 1 -> Dec 1 previous year"
                 (dt (2023, 12, 1, 0, 0), C.prev first (dt (2024, 1, 1, 0, 0)))

      val () = Harness.section "prev: weekdays at 09:00 (0 9 * * 1-5)"
      val wd = parseOrDie "0 9 * * 1-5"
      (* 2024-01-08 is Monday; previous firing before Mon 09:00 is Fri Jan 5. *)
      val () = checkDt "Mon 09:00 -> Fri 09:00 (skip weekend)"
                 (dt (2024, 1, 5, 9, 0), C.prev wd (dt (2024, 1, 8, 9, 0)))

      val () = Harness.section "prev/next: sub-second references"
      val noon = parseOrDie "0 12 * * *"
      val noon15 = dt (2024, 6, 15, 12, 0)
      val () = checkDt "prev from half a second past a firing"
                 (noon15, C.prev noon (dtn (2024, 6, 15, 12, 0, 0, 500000000)))
      val () = checkDt "prev from one nanosecond past a firing"
                 (noon15, C.prev noon (dtn (2024, 6, 15, 12, 0, 0, 1)))
      val () = checkDt "prev from the firing itself"
                 (dt (2024, 6, 14, 12, 0), C.prev noon noon15)
      val () = checkDt "prev from one nanosecond before a firing"
                 (dt (2024, 6, 14, 12, 0), C.prev noon (dtn (2024, 6, 15, 11, 59, 59, 999999999)))
      val () = checkDt "next from one nanosecond before a firing"
                 (noon15, C.next noon (dtn (2024, 6, 15, 11, 59, 59, 999999999)))
      val () = checkDt "next from one nanosecond past a firing"
                 (dt (2024, 6, 16, 12, 0), C.next noon (dtn (2024, 6, 15, 12, 0, 0, 1)))

      val () = Harness.section "prev/next: round-trip"
      val () = checkDt "next then prev returns origin"
                 (dt (2024, 6, 15, 9, 0), C.prev q (C.next q (dt (2024, 6, 15, 9, 0))))
    in
      ()
    end
end
