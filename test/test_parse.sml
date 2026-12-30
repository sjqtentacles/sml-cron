(* test_parse.sml -- parsing valid expressions and rejecting malformed ones. *)

structure ParseTests =
struct
  fun isSome (SOME _) = true
    | isSome NONE = false

  fun accepts s = isSome (Cron.parse s)
  fun rejects s = not (isSome (Cron.parse s))

  fun run () =
    let
      val () = Harness.section "parse: accepts valid expressions"
      val () = Harness.check "* * * * *"        (accepts "* * * * *")
      val () = Harness.check "*/15 * * * *"      (accepts "*/15 * * * *")
      val () = Harness.check "0 9 * * 1-5"        (accepts "0 9 * * 1-5")
      val () = Harness.check "0 0 1 * *"          (accepts "0 0 1 * *")
      val () = Harness.check "0 0 1,15 * *"       (accepts "0 0 1,15 * *")
      val () = Harness.check "5,10,15 * * * *"    (accepts "5,10,15 * * * *")
      val () = Harness.check "0-30/5 * * * *"     (accepts "0-30/5 * * * *")
      val () = Harness.check "0 0 * * 0"          (accepts "0 0 * * 0")
      val () = Harness.check "0 0 * * 6"          (accepts "0 0 * * 6")
      val () = Harness.check "0 0 1 1 *"          (accepts "0 0 1 1 *")
      val () = Harness.check "59 23 31 12 6"      (accepts "59 23 31 12 6")
      val () = Harness.check "*/1 */1 */1 */1 */1" (accepts "*/1 */1 */1 */1 */1")
      val () = Harness.check "30 2 1/1 * *"       (accepts "30 2 1/1 * *")
      val () = Harness.check "leading/trailing ws" (accepts "  0 9 * * 1-5  ")
      val () = Harness.check "tabs between fields" (accepts "0\t9\t*\t*\t1-5")

      val () = Harness.section "parse: steps past the end of the field"
      fun total s = (accepts s) handle Overflow => false
      val () = Harness.check "*/2147483647 in day-of-month" (total "* * */2147483647 * *")
      val () = Harness.check "1/2147483647 in minute"       (total "1/2147483647 * * * *")
      val () = Harness.check "0-59/2147483647 in minute"    (total "0-59/2147483647 * * * *")
      (* a step of 58 from 1 lands exactly on 59; a step of 59 lands past it *)
      fun fires (s, mi) =
        case Cron.parse s of
          SOME e => Cron.matches e (Support.dt (2024, 6, 15, 0, mi))
        | NONE => false
      val () = Harness.check "1/58 includes 59"   (fires ("1/58 * * * *", 59))
      val () = Harness.check "1/59 includes 1"    (fires ("1/59 * * * *", 1))
      val () = Harness.check "1/59 excludes 59"   (not (fires ("1/59 * * * *", 59)))

      val () = Harness.section "parse: rejects malformed expressions"
      val () = Harness.check "empty string"        (rejects "")
      val () = Harness.check "only whitespace"      (rejects "   ")
      val () = Harness.check "four fields"          (rejects "* * * *")
      val () = Harness.check "six fields"           (rejects "* * * * * *")
      val () = Harness.check "minute 60"            (rejects "60 * * * *")
      val () = Harness.check "hour 24"              (rejects "* 24 * * *")
      val () = Harness.check "dom 0"                (rejects "* * 0 * *")
      val () = Harness.check "dom 32"               (rejects "* * 32 * *")
      val () = Harness.check "month 0"              (rejects "* * * 0 *")
      val () = Harness.check "month 13"             (rejects "* * * 13 *")
      val () = Harness.check "dow 7"                (rejects "* * * * 7")
      val () = Harness.check "negative value"       (rejects "-1 * * * *")
      val () = Harness.check "non-numeric"          (rejects "x * * * *")
      val () = Harness.check "step zero"            (rejects "*/0 * * * *")
      val () = Harness.check "step negative"        (rejects "*/-2 * * * *")
      val () = Harness.check "bad range hi<lo"      (rejects "5-2 * * * *")
      val () = Harness.check "range out of bounds"  (rejects "0-60 * * * *")
      (* An oversized numeric field must be rejected, not overflow the default
         `int`: Int.fromString raises Overflow past 2^31 on a 32-bit int
         (MLton) but accepts it on a 63-bit int (Poly/ML). The parser bounds
         it so the result is NONE (rejected) byte-identically on both. *)
      val () = Harness.check "oversized minute (12 digits)"
                                                    (rejects "999999999999 * * * *")
      val () = Harness.check "minute at 2^31"       (rejects "2147483648 * * * *")
      val () = Harness.check "oversized field does not raise"
                   ((Cron.parse "999999999999 * * * *"; true) handle _ => false)
      val () = Harness.check "empty list element"   (rejects "1,,2 * * * *")
      val () = Harness.check "trailing comma"       (rejects "1,2, * * * *")
      val () = Harness.check "dangling dash"        (rejects "1- * * * *")
      val () = Harness.check "dangling slash"       (rejects "5/ * * * *")
      val () = Harness.check "double slash"         (rejects "*/2/3 * * * *")
      val () = Harness.check "letters in range"     (rejects "a-b * * * *")
    in
      ()
    end
end
