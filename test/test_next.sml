(* test_next.sml -- `next` across minute/hour/day/month/year rollovers. *)

structure NextTests =
struct
  open Support
  structure C = Cron

  fun run () =
    let
      val () = Harness.section "next: every minute steps by one minute"
      val every = parseOrDie "* * * * *"
      val () = checkDt "next minute" (dt (2024, 6, 15, 9, 1), C.next every (dt (2024, 6, 15, 9, 0)))
      val () = checkDt "strictly after aligned" (dt (2024, 6, 15, 9, 1), C.next every (dt (2024, 6, 15, 9, 0)))
      val () = checkDt "from mid-minute -> next whole minute"
                 (dt (2024, 6, 15, 9, 1), C.next every (dts (2024, 6, 15, 9, 0, 30)))

      val () = Harness.section "next: hour rollover (*/15)"
      val q = parseOrDie "*/15 * * * *"
      val () = checkDt "09:00 -> 09:15" (dt (2024, 6, 15, 9, 15), C.next q (dt (2024, 6, 15, 9, 0)))
      val () = checkDt "09:45 -> 10:00" (dt (2024, 6, 15, 10, 0), C.next q (dt (2024, 6, 15, 9, 45)))
      val () = checkDt "09:50 -> 10:00" (dt (2024, 6, 15, 10, 0), C.next q (dt (2024, 6, 15, 9, 50)))

      val () = Harness.section "next: day rollover (0 0 * * *)"
      val midnight = parseOrDie "0 0 * * *"
      val () = checkDt "mid-day -> next midnight"
                 (dt (2024, 6, 16, 0, 0), C.next midnight (dt (2024, 6, 15, 13, 37)))
      val () = checkDt "exactly midnight -> next midnight"
                 (dt (2024, 6, 16, 0, 0), C.next midnight (dt (2024, 6, 15, 0, 0)))

      val () = Harness.section "next: month rollover (0 0 1 * *)"
      val first = parseOrDie "0 0 1 * *"
      val () = checkDt "mid-month -> 1st next month"
                 (dt (2024, 7, 1, 0, 0), C.next first (dt (2024, 6, 15, 12, 0)))
      val () = checkDt "Jan 1 -> Feb 1"
                 (dt (2024, 2, 1, 0, 0), C.next first (dt (2024, 1, 1, 0, 0)))

      val () = Harness.section "next: year rollover"
      val () = checkDt "Dec 15 -> Jan 1 next year"
                 (dt (2025, 1, 1, 0, 0), C.next first (dt (2024, 12, 15, 9, 0)))
      val nye = parseOrDie "59 23 31 12 *"
      val () = checkDt "just before NYE -> Dec 31 23:59"
                 (dt (2024, 12, 31, 23, 59), C.next nye (dt (2024, 1, 1, 0, 0)))
      val () = checkDt "NYE -> next year's NYE"
                 (dt (2025, 12, 31, 23, 59), C.next nye (dt (2024, 12, 31, 23, 59)))

      val () = Harness.section "next: weekdays at 09:00 (0 9 * * 1-5)"
      val wd = parseOrDie "0 9 * * 1-5"
      (* 2024-01-05 is Friday; next weekday firing after Fri 09:00 is Mon 08. *)
      val () = checkDt "Fri 09:00 -> Mon 09:00 (skip weekend)"
                 (dt (2024, 1, 8, 9, 0), C.next wd (dt (2024, 1, 5, 9, 0)))
      val () = checkDt "Sat -> Mon 09:00"
                 (dt (2024, 1, 8, 9, 0), C.next wd (dt (2024, 1, 6, 12, 0)))

      val () = Harness.section "next: leap day (0 0 29 2 *)"
      val leap = parseOrDie "0 0 29 2 *"
      (* 2024 is a leap year, 2025-2027 are not, 2028 is. *)
      val () = checkDt "2024-02-29 -> 2028-02-29"
                 (dt (2028, 2, 29, 0, 0), C.next leap (dt (2024, 2, 29, 0, 0)))
    in
      ()
    end
end
