(* test_nextn.sml -- `nextN` returns ascending, distinct firing instants. *)

structure NextNTests =
struct
  open Support
  structure C = Cron

  fun ascending [] = true
    | ascending [_] = true
    | ascending (a :: b :: rest) =
        D.toEpochSecond a < D.toEpochSecond b andalso ascending (b :: rest)

  fun run () =
    let
      val () = Harness.section "nextN: count and ordering"
      val q = parseOrDie "*/15 * * * *"
      val xs = C.nextN q (dt (2024, 6, 15, 9, 0)) 4
      val () = Harness.checkInt "returns 4 instants" (4, List.length xs)
      val () = Harness.checkBool "strictly ascending" (true, ascending xs)
      val () = checkDt "1st = 09:15" (dt (2024, 6, 15, 9, 15), List.nth (xs, 0))
      val () = checkDt "2nd = 09:30" (dt (2024, 6, 15, 9, 30), List.nth (xs, 1))
      val () = checkDt "3rd = 09:45" (dt (2024, 6, 15, 9, 45), List.nth (xs, 2))
      val () = checkDt "4th = 10:00" (dt (2024, 6, 15, 10, 0), List.nth (xs, 3))

      val () = Harness.section "nextN: matches iterated next"
      val first = parseOrDie "0 0 1 * *"
      val ms = C.nextN first (dt (2024, 6, 15, 0, 0)) 3
      val () = checkDt "1st = Jul 1" (dt (2024, 7, 1, 0, 0), List.nth (ms, 0))
      val () = checkDt "2nd = Aug 1" (dt (2024, 8, 1, 0, 0), List.nth (ms, 1))
      val () = checkDt "3rd = Sep 1" (dt (2024, 9, 1, 0, 0), List.nth (ms, 2))

      val () = Harness.section "nextN: edge counts"
      val () = Harness.checkInt "n = 0 -> []" (0, List.length (C.nextN q (dt (2024, 6, 15, 9, 0)) 0))
      val () = Harness.checkInt "n < 0 -> []" (0, List.length (C.nextN q (dt (2024, 6, 15, 9, 0)) ~3))
      val () = Harness.checkInt "n = 1 -> one" (1, List.length (C.nextN q (dt (2024, 6, 15, 9, 0)) 1))
    in
      ()
    end
end
