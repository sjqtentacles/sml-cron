(* test_matches.sml -- `matches` for hand-picked timestamps.

   Reference DOW anchors (0 = Sunday): 2024-01-01 was a Monday (1),
   2024-01-06 a Saturday (6), 2024-01-07 a Sunday (0). *)

structure MatchTests =
struct
  open Support
  structure C = Cron

  fun run () =
    let
      val () = Harness.section "matches: every minute (* * * * *)"
      val every = parseOrDie "* * * * *"
      val () = Harness.checkBool "matches aligned instant" (true, C.matches every (dt (2024, 1, 1, 0, 0)))
      val () = Harness.checkBool "matches arbitrary minute" (true, C.matches every (dt (2024, 6, 15, 13, 37)))
      val () = Harness.checkBool "rejects non-zero second" (false, C.matches every (dts (2024, 6, 15, 13, 37, 30)))

      val () = Harness.section "matches: */15 * * * *"
      val q = parseOrDie "*/15 * * * *"
      val () = Harness.checkBool "00 matches" (true, C.matches q (dt (2024, 6, 15, 9, 0)))
      val () = Harness.checkBool "15 matches" (true, C.matches q (dt (2024, 6, 15, 9, 15)))
      val () = Harness.checkBool "30 matches" (true, C.matches q (dt (2024, 6, 15, 9, 30)))
      val () = Harness.checkBool "45 matches" (true, C.matches q (dt (2024, 6, 15, 9, 45)))
      val () = Harness.checkBool "07 rejected" (false, C.matches q (dt (2024, 6, 15, 9, 7)))

      val () = Harness.section "matches: weekdays at 09:00 (0 9 * * 1-5)"
      val wd = parseOrDie "0 9 * * 1-5"
      val () = Harness.checkBool "Mon 09:00 matches" (true, C.matches wd (dt (2024, 1, 1, 9, 0)))
      val () = Harness.checkBool "Fri 09:00 matches" (true, C.matches wd (dt (2024, 1, 5, 9, 0)))
      val () = Harness.checkBool "Sat 09:00 rejected" (false, C.matches wd (dt (2024, 1, 6, 9, 0)))
      val () = Harness.checkBool "Sun 09:00 rejected" (false, C.matches wd (dt (2024, 1, 7, 9, 0)))
      val () = Harness.checkBool "Mon 09:01 rejected" (false, C.matches wd (dt (2024, 1, 1, 9, 1)))
      val () = Harness.checkBool "Mon 10:00 rejected" (false, C.matches wd (dt (2024, 1, 1, 10, 0)))

      val () = Harness.section "matches: first of month (0 0 1 * *)"
      val first = parseOrDie "0 0 1 * *"
      val () = Harness.checkBool "Jan 1 00:00 matches" (true, C.matches first (dt (2024, 1, 1, 0, 0)))
      val () = Harness.checkBool "Feb 1 00:00 matches" (true, C.matches first (dt (2024, 2, 1, 0, 0)))
      val () = Harness.checkBool "Jan 2 00:00 rejected" (false, C.matches first (dt (2024, 1, 2, 0, 0)))
      val () = Harness.checkBool "Jan 1 00:01 rejected" (false, C.matches first (dt (2024, 1, 1, 0, 1)))

      val () = Harness.section "matches: dom/dow union (0 0 13 * 5)"
      (* Both dom (13) and dow (5=Friday) restricted: fires on the 13th OR any
         Friday. 2024-09-13 is a Friday (both). 2024-12-13 is a Friday too. *)
      val fri13 = parseOrDie "0 0 13 * 5"
      val () = Harness.checkBool "the 13th (any day) matches" (true, C.matches fri13 (dt (2024, 1, 13, 0, 0)))
      val () = Harness.checkBool "a Friday non-13th matches" (true, C.matches fri13 (dt (2024, 1, 5, 0, 0)))
      val () = Harness.checkBool "non-13 non-Friday rejected" (false, C.matches fri13 (dt (2024, 1, 6, 0, 0)))

      val () = Harness.section "matches: dom restricted, dow star -> intersection"
      val dom15 = parseOrDie "0 0 15 * *"
      val () = Harness.checkBool "15th matches regardless of weekday" (true, C.matches dom15 (dt (2024, 1, 15, 0, 0)))
      val () = Harness.checkBool "14th rejected" (false, C.matches dom15 (dt (2024, 1, 14, 0, 0)))

      val () = Harness.section "matches: day rule by leading `*` (dom x dow)"
      (* January 2024: the 1st is an odd Monday, the 3rd an odd Wednesday, the
         8th an even Monday, the 10th an even Wednesday. A day field that begins
         with `*` makes the two fields intersect. */2 in day-of-week is
         Sun, Tue, Thu, Sat; the 7th is an odd Sunday, the 6th an even
         Saturday. *)
      fun days (dom, dow) =
        let val e = parseOrDie ("0 0 " ^ dom ^ " * " ^ dow)
        in List.filter (fn d => C.matches e (dt (2024, 1, d, 0, 0)))
             [1, 3, 6, 7, 8, 10]
        end
      fun chk (dom, dow, expected) =
        Harness.checkIntList (dom ^ " with " ^ dow) (expected, days (dom, dow))
      val () = chk ("*", "*", [1, 3, 6, 7, 8, 10])
      val () = chk ("*", "*/2", [6, 7])
      val () = chk ("*", "1", [1, 8])
      val () = chk ("*/2", "*", [1, 3, 7])
      val () = chk ("*/2", "*/2", [7])
      val () = chk ("*/2", "1", [1])
      val () = chk ("3,8", "*", [3, 8])
      val () = chk ("3,7", "*/2", [7])
      val () = chk ("3,8", "1", [1, 3, 8])
      val () = chk ("1-31/2", "1", [1, 3, 7, 8])

      val () = Harness.section "matches: list of months (0 0 1 1,7 *)"
      val janJul = parseOrDie "0 0 1 1,7 *"
      val () = Harness.checkBool "Jan 1 matches" (true, C.matches janJul (dt (2024, 1, 1, 0, 0)))
      val () = Harness.checkBool "Jul 1 matches" (true, C.matches janJul (dt (2024, 7, 1, 0, 0)))
      val () = Harness.checkBool "Apr 1 rejected" (false, C.matches janJul (dt (2024, 4, 1, 0, 0)))
    in
      ()
    end
end
