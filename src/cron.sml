(* cron.sml

   Implementation of CRON.

   Each of the five fields is compiled to a boolean membership predicate over
   its integer range (precomputed as a sorted int list of allowed values). The
   schedule additionally records whether the day-of-month and day-of-week
   fields began with `*`, which selects the Vixie union/intersection rule for days.

   `matches` is a pure membership test. `next`/`prev` work on epoch seconds
   (exact `LargeInt.int`, so safe on 32-bit MLton) and step from the minute
   boundary adjacent to the reference instant, one minute at a time on days that
   match and a whole day at a time over days that do not, capped at a bounded
   horizon so impossible schedules terminate. *)

structure Cron :> CRON =
struct
  structure D = DateTime

  type datetime = D.datetime

  exception Unsatisfiable

  (* A field: the set of permitted values (sorted, distinct) and whether the
     source token began with `*` (needed for the day union rule). *)
  type field = { values : int list, star : bool }

  type expr =
    { minute : field
    , hour   : field
    , dom    : field
    , month  : field
    , dow    : field }

  (* ----- Parsing ------------------------------------------------------- *)

  (* Search horizon. The largest gap between consecutive firings of a *possible*
     schedule is Feb 29 on one given weekday (`0 0 29 2 */7`): normally at most
     28 years, but 40 across a century year that is not a leap year. *)
  val searchYears = 41

  fun member (x, xs) = List.exists (fn y => y = x) xs

  (* Insert keeping the list sorted ascending and distinct. *)
  fun insert (x, []) = [x]
    | insert (x, y :: ys) =
        if x = y then y :: ys
        else if x < y then x :: y :: ys
        else y :: insert (x, ys)

  (* Parse a decimal field to the default `int`, returning NONE when out of the
     signed 32-bit range. `Int.fromString` RAISES Overflow past 2^31 on a
     32-bit `int` (MLton) yet accepts far larger values on a 63-bit `int`
     (Poly/ML) -- an untrusted oversized field would crash one compiler and
     diverge on the other. Going through IntInf and bounds-checking keeps the
     parse total and byte-identical; an out-of-range field is NONE (rejected). *)
  fun parseInt s =
    if s = "" orelse not (CharVector.all Char.isDigit s) then NONE
    else
      (case IntInf.fromString s of
           SOME n =>
             if n >= ~2147483648 andalso n <= 2147483647
             then SOME (IntInf.toInt n) else NONE
         | NONE => NONE)

  (* Split a string on a single delimiter char into its (non-empty-checked)
     pieces, preserving empties so we can reject things like "1,,2". *)
  fun splitOn delim s =
    let
      fun loop (i, start, acc) =
        if i >= String.size s then
          List.rev (String.substring (s, start, i - start) :: acc)
        else if String.sub (s, i) = delim then
          loop (i + 1, i + 1, String.substring (s, start, i - start) :: acc)
        else
          loop (i + 1, start, acc)
    in
      loop (0, 0, [])
    end

  (* Parse one comma-element of a field given the field's [lo, hi] range.
     Handles: *, */n, a, a-b, a-b/n, a/n. Returns the list of matched values,
     or NONE if malformed / out of range. *)
  fun parseElement (lo, hi) tok =
    let
      (* Apply an optional step to a base range [a,b]. step must be >= 1. *)
      fun withStep (a, b, step) =
        if step < 1 then NONE
        else
          let
            fun gather (v, acc) =
              (* compare before adding: v + step may not fit in an int *)
              if step > b - v then List.rev (v :: acc)
              else gather (v + step, v :: acc)
          in
            SOME (gather (a, []))
          end

      (* Parse the "base" (before any '/') into a range (a, b, isStar). *)
      fun parseBase base =
        if base = "*" then SOME (lo, hi, true)
        else
          (case splitOn #"-" base of
             [single] =>
               (case parseInt single of
                  SOME v => if v >= lo andalso v <= hi then SOME (v, v, false) else NONE
                | NONE => NONE)
           | [a, b] =>
               (case (parseInt a, parseInt b) of
                  (SOME av, SOME bv) =>
                    if av >= lo andalso bv <= hi andalso av <= bv
                    then SOME (av, bv, false)
                    else NONE
                | _ => NONE)
           | _ => NONE)
    in
      case splitOn #"/" tok of
        [base] =>
          (case parseBase base of
             SOME (a, b, _) => withStep (a, b, 1)
           | NONE => NONE)
      | [base, stepStr] =>
          (case (parseBase base, parseInt stepStr) of
             (SOME (a, b, isStar), SOME step) =>
               (* For "a/n" (a bare single value, not `*` and not a range)
                  the step runs from a up to the field maximum. *)
               let
                 val isSingle = (not isStar) andalso not (String.isSubstring "-" base)
                 val b' = if isSingle then hi else b
               in
                 withStep (a, b', step)
               end
           | _ => NONE)
      | _ => NONE
    end

  (* Parse a whole field (comma-separated list of elements). *)
  fun parseField (lo, hi) s =
    let
      val star = String.isPrefix "*" s
      val elems = splitOn #"," s
      fun go ([], acc) = SOME acc
        | go (e :: es, acc) =
            (case parseElement (lo, hi) e of
               SOME vs => go (es, List.foldl insert acc vs)
             | NONE => NONE)
    in
      if List.exists (fn e => e = "") elems then NONE
      else
        case go (elems, []) of
          SOME values => SOME { values = values, star = star }
        | NONE => NONE
    end

  (* Tokenize on runs of spaces/tabs; ignores leading/trailing whitespace. *)
  fun fields s =
    String.tokens (fn c => c = #" " orelse c = #"\t") s

  fun parse s =
    case fields s of
      [mi, hr, dm, mo, dw] =>
        (case ( parseField (0, 59) mi
              , parseField (0, 23) hr
              , parseField (1, 31) dm
              , parseField (1, 12) mo
              , parseField (0, 6)  dw ) of
           (SOME fmi, SOME fhr, SOME fdm, SOME fmo, SOME fdw) =>
             SOME { minute = fmi, hour = fhr, dom = fdm, month = fmo, dow = fdw }
         | _ => NONE)
    | _ => NONE

  (* ----- Matching ------------------------------------------------------ *)

  fun fieldHas (f : field) v = member (v, #values f)

  (* Do the month and the two day fields accept this date? *)
  fun matchesDate (e : expr) ({ year, month, day } : D.date) =
      fieldHas (#month e) month
      andalso
        let
          val dowVal = D.dayOfWeek { year = year, month = month, day = day }
          val domStar = #star (#dom e)
          val dowStar = #star (#dow e)
          val domOk = fieldHas (#dom e) day
          val dowOk = fieldHas (#dow e) dowVal
        in
          (* Vixie rule: if neither dom nor dow began with `*`, a day matches
             when EITHER holds; otherwise when both do. *)
          if (not domStar) andalso (not dowStar)
          then domOk orelse dowOk
          else domOk andalso dowOk
        end

  fun matches (e : expr) (dtv : datetime) =
    let
      val { date, time = { hour, minute, second, nano } } = dtv
    in
      second = 0 andalso nano = 0
      andalso fieldHas (#minute e) minute
      andalso fieldHas (#hour e) hour
      andalso matchesDate e date
    end

  (* ----- Bounded scan -------------------------------------------------- *)

  val secondsPerMinute : LargeInt.int = 60
  val secondsPerDay    : LargeInt.int = 86400
  (* Horizon in seconds; generous (366 days/year) so leap cases are covered. *)
  val horizonSeconds : LargeInt.int =
    LargeInt.fromInt searchYears * 366 * secondsPerDay

  (* Floor an epoch-second count down to its minute boundary. *)
  fun floorToMinute s =
    let val r = s mod secondsPerMinute
    in if r = 0 then s else s - r end

  fun nextFrom (e : expr) (startSec : LargeInt.int) =
    (* Return the first matching epoch second, skipping to the next midnight
       from a day that cannot match. *)
    let
      val limit = startSec + horizonSeconds
      fun loop sec =
        if sec > limit then raise Unsatisfiable
        else
          let val dtv = D.fromEpochSecond sec
          in
            if not (matchesDate e (#date dtv))
            then loop (sec - sec mod secondsPerDay + secondsPerDay)
            else if matches e dtv then sec
            else loop (sec + secondsPerMinute)
          end
    in
      loop startSec
    end

  fun prevFrom (e : expr) (startSec : LargeInt.int) =
    let
      val limit = startSec - horizonSeconds
      fun loop sec =
        if sec < limit then raise Unsatisfiable
        else
          let val dtv = D.fromEpochSecond sec
          in
            (* 23:59 of the day before, from a day that cannot match *)
            if not (matchesDate e (#date dtv))
            then loop (sec - sec mod secondsPerDay - secondsPerMinute)
            else if matches e dtv then sec
            else loop (sec - secondsPerMinute)
          end
    in
      loop startSec
    end

  fun next e dtv =
    let
      val now = D.toEpochSecond dtv
      (* Strictly after: start at the next minute boundary. *)
      val start = floorToMinute now + secondsPerMinute
    in
      D.fromEpochSecond (nextFrom e start)
    end

  fun prev e dtv =
    let
      val now = D.toEpochSecond dtv
      (* Strictly before: start at the previous minute boundary. If the
         reference is exactly on a minute boundary, step back a full minute.
         The epoch second drops the nanoseconds, so check those too. *)
      val fl = floorToMinute now
      val start = if fl = now andalso #nano (#time dtv) = 0 then fl - secondsPerMinute else fl
    in
      D.fromEpochSecond (prevFrom e start)
    end

  fun nextN e dtv n =
    if n <= 0 then []
    else
      let
        val first = D.toEpochSecond (next e dtv)
        fun loop (0, _, acc) = List.rev acc
          | loop (k, prevSec, acc) =
              let val s = nextFrom e (prevSec + secondsPerMinute)
              in loop (k - 1, s, D.fromEpochSecond s :: acc) end
      in
        loop (n - 1, first, [D.fromEpochSecond first])
      end
end
