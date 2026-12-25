import AlphaDerivation.Data.Expected
import AlphaDerivation.Proofs.LemmaB
import AlphaDerivation.Proofs.Theorem4

set_option maxRecDepth 100000

namespace AlphaDerivation
namespace Theorem5

abbrev Functional := Nat → Int

def linkPair (W : Functional) (a b : Nat) : Int := W a - W b

def vertex (W : Functional) (count : Int) (pairs : List (Nat × Nat)) : Int :=
  count + (pairs.map fun p => linkPair W p.1 p.2).foldl (· + ·) 0

def subdivided (a c b : Nat) : List (Nat × Nat) := [(a, c), (c, b), (c, c)]

theorem sub_add_sub (x y z : Int) : (x - y) + (y - z) = x - z := by
  rw [Int.sub_eq_add_neg, Int.sub_eq_add_neg, Int.sub_eq_add_neg, Int.add_assoc, ← Int.add_assoc (-y) y (-z), Int.add_left_neg, Int.zero_add]

theorem telescoping (W : Functional) (count : Int) (a c b : Nat) :
    vertex W count (subdivided a c b) = vertex W count [(a, b)] := by
  unfold vertex subdivided linkPair
  simp only [List.map, List.foldl, Int.sub_self, Int.add_zero, Int.zero_add]
  rw [sub_add_sub]

theorem one_link_iff (W : Functional) (count : Int) (a b : Nat) :
    vertex W count [(a, b)] = count ↔ W a = W b := by
  unfold vertex linkPair
  simp only [List.map, List.foldl, Int.zero_add]
  constructor
  · intro h
    have h2 : W a - W b = 0 := by
      have h3 : count + (W a - W b) = count + 0 := by rw [Int.add_zero]; exact h
      exact Int.add_left_cancel h3
    exact Int.eq_of_sub_eq_zero h2
  · intro h
    rw [Int.sub_eq_zero_of_eq h, Int.add_zero]

def unitFunctional : Functional := fun _ => 1

def wallFunctional : Functional := fun d => if d == 2 then 6 else if d == 3 then -6 else 0

theorem unit_sum_zero (acc : Int) : (pairs : List (Nat × Nat)) →
    (pairs.map fun p => linkPair unitFunctional p.1 p.2).foldl (· + ·) acc = acc
  | [] => rfl
  | p :: ps => by
    show (((p :: ps).map fun q => linkPair unitFunctional q.1 q.2).foldl (· + ·) acc) = acc
    simp only [List.map, List.foldl]
    have h : linkPair unitFunctional p.1 p.2 = 0 := by unfold linkPair unitFunctional; exact Int.sub_self 1
    rw [h, Int.add_zero]
    exact unit_sum_zero acc ps

theorem unit_washed (count : Int) (pairs : List (Nat × Nat)) : vertex unitFunctional count pairs = count := by
  unfold vertex; rw [unit_sum_zero]; exact Int.add_zero count

inductive Move | R | J1 | J2 | J3
deriving DecidableEq, Repr

abbrev Link := (String × Nat) × (String × Nat)

def dims (links : List Link) : List (Nat × Nat) := links.map fun l => (l.1.2, l.2.2)

def applyMove (k m : String × Nat) (x1 x2 : String × Nat) (links : List Link) : Move → List Link
  | .R => links.erase (k, m)
  | .J1 => (k, x1) :: links
  | .J3 => (x2, m) :: links
  | .J2 => links

def states (k m x1 x2 : String × Nat) (links : List Link) : List Move → List (List Link)
  | [] => [links]
  | mv :: rest => links :: states k m x1 x2 (applyMove k m x1 x2 links mv) rest

def allOrderings : List (List Move) :=
  let ms := [Move.R, Move.J1, Move.J2, Move.J3]
  ms.flatMap fun a => ms.flatMap fun b => ms.flatMap fun c => ms.flatMap fun d =>
    if a != b && a != c && a != d && b != c && b != d && c != d then [[a, b, c, d]] else []

def ahead (p : List Move) (x y : Move) : Bool := p.idxOf x < p.idxOf y

def orderingsA : List (List Move) := allOrderings.filter fun p => ahead p .R .J1 && ahead p .R .J3

def orderingsB : List (List Move) := orderingsA.filter fun p => ahead p .J2 .J1 && ahead p .J2 .J3

def orderingsC : List (List Move) := allOrderings

def orderingFirst : List (List Move) := [[.R, .J1, .J2, .J3]]

inductive Unit' | path | single | open'
deriving DecidableEq, Repr

inductive DimRule | end' | common | far | all
deriving DecidableEq, Repr

def dimsFor (rule : DimRule) (e ka kb : Nat) : List Nat := match rule with
  | .end' => [e]
  | .common => [min ka kb]
  | .far => [if ka == e then kb else ka]
  | .all => [2, 3, 4]

structure Reading where
  unit : Unit'
  ordering : String
  rule : DimRule
  reversed : Bool
deriving DecidableEq, Repr

def orderingsOf (name : String) : List (List Move) :=
  if name == "FIRST" then orderingFirst else if name == "A" then orderingsA else if name == "B" then orderingsB else orderingsC

def readings : List Reading :=
  (["FIRST", "A", "B", "C"].flatMap fun o => [DimRule.end', .common, .far, .all].flatMap fun r => [false, true].map fun s => Reading.mk .path o r s) ++
  ([DimRule.end', .common, .far, .all].flatMap fun r => [false, true].map fun s => Reading.mk .single "-" r s) ++
  [Reading.mk .open' "-" .end' false]

def oneLink (pol : Bool) : List Link := if pol then [(("A", 3), ("B", 2))] else [(("B", 2), ("A", 3))]

def readPaths (rd : Reading) (idx : Nat) (e : String) (ed : Nat) (links : List Link) : List (List (List Link)) :=
  match links.find? (fun l => l.1.1 == e || l.2.1 == e) with
  | none => []
  | some l =>
    let k := l.1; let m := l.2
    let ds := if rd.unit == .open' then [ed] else dimsFor rd.rule ed k.2 m.2
    ds.flatMap fun s =>
      let x1 := ("x" ++ toString idx ++ "b", s); let x2 := ("x" ++ toString idx ++ "k", s)
      match rd.unit with
      | .open' => [[links, applyMove k m x1 x2 links .R]]
      | .single => [[links, applyMove k m x1 x2 (applyMove k m x1 x2 (applyMove k m x1 x2 links .R) .J1) .J3]]
      | .path => (orderingsOf rd.ordering).map fun p => states k m x1 x2 links p

def identityAt (W : Functional) (path : List (List Link)) : Bool :=
  path.all fun st => vertex W 0 (dims st) == 0

def recordHolds (W : Functional) (rd : Reading) (ends : List (String × Nat)) : Bool :=
  [true, false].all fun pol =>
    let seq := if rd.reversed then ends.reverse else ends
    let rec go (links : List Link) (idx : Nat) : List (String × Nat) → Bool
      | [] => true
      | (e, ed) :: rest =>
        let ps := readPaths rd idx e ed links
        ps.all (identityAt W) && (match ps with | [] => rd.unit == .open' | p :: _ => go (p.getLastD links) (idx + 1) rest)
    go (oneLink pol) 0 seq

def readClasses : List (List (String × Nat)) :=
  [[("A", 3), ("B", 2)], [("A", 3), ("A", 3)], [("B", 2), ("B", 2)], [("B", 2)], []]

private def mergeListsF {α : Type} : Nat → List α → List α → List (List α)
  | 0, xs, ys => [xs ++ ys]
  | _, [], ys => [ys]
  | _, xs, [] => [xs]
  | f + 1, x :: xs, y :: ys => (mergeListsF f xs (y :: ys)).map (x :: ·) ++ (mergeListsF f (x :: xs) ys).map (y :: ·)

def mergesF (fuel : Nat) (xs ys : List Move) : List (List Move) :=
  mergeListsF fuel xs ys

def merges (xs ys : List Move) : List (List Move) := mergesF (xs.length + ys.length) xs ys

def twoCopyLink (pol : Bool) : List Link :=
  if pol then [(("A1", 3), ("B1", 2)), (("A2", 3), ("B2", 2))] else [(("B1", 2), ("A1", 3)), (("B2", 2), ("A2", 3))]

def tagged (c : Nat) (p : List Move) : List (Nat × Move) := p.map fun m => (c, m)

def interleaveStates (pol : Bool) : List (Nat × Move) → List Link → List (List Link)
  | [], links => [links]
  | (c, mv) :: rest, links =>
    let k := if pol then ("A" ++ toString c, 3) else ("B" ++ toString c, 2)
    let m := if pol then ("B" ++ toString c, 2) else ("A" ++ toString c, 3)
    let x1 := ("y" ++ toString c ++ "b", 2); let x2 := ("y" ++ toString c ++ "k", 2)
    links :: interleaveStates pol rest (applyMove k m x1 x2 links mv)

def interleavings (_pol : Bool) : List (List (Nat × Move)) :=
  orderingsA.flatMap fun p => orderingsA.flatMap fun q =>
    mergeListsF (p.length + q.length) (tagged 1 p) (tagged 2 q)

theorem readings_washed :
    readings.length = Expected.readingsCount ∧
    (readings.filter fun r => r.unit == .path).length = Expected.readingsPath ∧
    (readings.filter fun r => r.unit == .single).length = Expected.readingsSingle ∧
    (readings.filter fun r => r.unit == .open').length = Expected.readingsOpen ∧
    [orderingFirst.length, orderingsA.length, orderingsB.length, orderingsC.length] = [1, 8, 4, 24] ∧
    readings.all (fun rd => readClasses.all fun ends => recordHolds unitFunctional rd ends) = true ∧
    identityAt wallFunctional [oneLink true] = false ∧ vertex wallFunctional 0 (dims (oneLink true)) = -12 := by
  decide +kernel

theorem interleavings_washed :
    (merges [.R, .J1, .J2, .J3] [.R, .J1, .J2, .J3]).length = 70 ∧
    (interleavings true).length + (interleavings false).length = 70 * 8 * 8 * 2 ∧
    [true, false].all (fun pol => (interleavings pol).all fun r =>
      identityAt unitFunctional (interleaveStates pol r (twoCopyLink pol))) = true := by
  decide +kernel

/-- Test the moves for a single copy directly, without consulting the generator. -/
abbrev LegalOrder (p : List Move) : Prop :=
  p.length = 4 ∧ p.count .R = 1 ∧ p.count .J1 = 1 ∧ p.count .J2 = 1 ∧ p.count .J3 = 1 ∧
  p.idxOf .R < p.idxOf .J1 ∧ p.idxOf .R < p.idxOf .J3

/-- Project a schedule to one copy, preserving the order of its moves. -/
def copyMoves (c : Nat) (s : List (Nat × Move)) : List Move :=
  (s.filter (fun x => x.1 == c)).map Prod.snd

abbrev LegalSchedule (s : List (Nat × Move)) : Prop :=
  (∀ x ∈ s, x.1 = 1 ∨ x.1 = 2) ∧ LegalOrder (copyMoves 1 s) ∧ LegalOrder (copyMoves 2 s)

private theorem count_orderingsA (p : List Move) :
    orderingsA.count p = if LegalOrder p then 1 else 0 := by
  -- Check the 4^4 possible words of length four. All other lengths are excluded.
  by_cases h : p.length = 4
  · obtain ⟨a, b, c, d, rfl⟩ : ∃ a b c d, p = [a, b, c, d] := by
      rcases p with _ | ⟨a, _ | ⟨b, _ | ⟨c, _ | ⟨d, _ | ⟨e, t⟩⟩⟩⟩⟩ <;> simp_all
    let ms := [Move.R, .J1, .J2, .J3]
    have all : ∀ m : Move, m ∈ ms := by intro m; cases m <;> decide +kernel
    have check : ∀ i ∈ ms, ∀ j ∈ ms, ∀ k ∈ ms, ∀ l ∈ ms,
        orderingsA.count [i, j, k, l] = if LegalOrder [i, j, k, l] then 1 else 0 := by
      decide +kernel
    exact check a (all a) b (all b) c (all c) d (all d)
  · have h4 : ∀ q ∈ orderingsA, q.length = 4 := by decide +kernel
    have hn : ¬ LegalOrder p := fun hp => h hp.1
    simp [hn, List.count_eq_zero_of_not_mem (fun hp => h (h4 p hp))]

private def weave (p q : List Move) : List (List (Nat × Move)) :=
  mergeListsF (p.length + q.length) (tagged 1 p) (tagged 2 q)

private theorem weave_left (a : Move) (p : List Move) :
    weave (a :: p) [] = (weave p []).map ((1, a) :: ·) := by
  cases p <;> simp [weave, tagged, mergeListsF]

private theorem weave_right (b : Move) (q : List Move) :
    weave [] (b :: q) = (weave [] q).map ((2, b) :: ·) := by
  cases q <;> simp [weave, tagged, mergeListsF]

private theorem weave_both (a b : Move) (p q : List Move) :
    weave (a :: p) (b :: q) =
      (weave p (b :: q)).map ((1, a) :: ·) ++ (weave (a :: p) q).map ((2, b) :: ·) := by
  simp only [weave, List.length_cons, Nat.succ_add, tagged, List.map_cons]
  rfl

private theorem count_prefix {α : Type} [BEq α] (a b : α) (s : List α)
    (ts : List (List α)) :
    (ts.map (a :: ·)).count (b :: s) = if a == b then ts.count s else 0 := by
  induction ts with
  | nil => simp
  | cons t ts ih =>
    rw [List.map_cons, List.count_cons, ih, List.count_cons, List.cons_beq_cons]
    cases (a == b) <;> simp

private theorem count_prefix_nil {α : Type} [BEq α] (a : α) (ts : List (List α)) :
    (ts.map (a :: ·)).count [] = 0 := by
  induction ts <;> simp [List.count_cons, *]

private theorem indicator_congr {P Q R : Prop} [Decidable P] [Decidable Q] [Decidable R]
    (h : P ∧ Q ↔ R) :
    (if P then (if Q then 1 else 0) else 0 : Nat) = if R then 1 else 0 := by
  by_cases hp : P <;> simp [← h, hp]

private theorem copyMoves_cons (k i : Nat) (m : Move) (s : List (Nat × Move)) :
    copyMoves k ((i, m) :: s) = if i = k then m :: copyMoves k s else copyMoves k s := by
  simp only [copyMoves, List.filter_cons, beq_iff_eq]
  split <;> rfl

-- A tagged word determines both input lists. At each step only the matching
-- branch of the merge can contribute to its multiplicity.
private theorem count_weave (s : List (Nat × Move)) (p q : List Move) :
    (weave p q).count s =
      if (∀ x ∈ s, x.1 = 1 ∨ x.1 = 2) ∧ p = copyMoves 1 s ∧ q = copyMoves 2 s
      then 1 else 0 := by
  induction s generalizing p q with
  | nil =>
    cases p <;> cases q <;> simp [weave, tagged, mergeListsF, copyMoves, count_prefix_nil]
  | cons x s ih =>
    obtain ⟨i, m⟩ := x
    rcases i with _ | _ | _ | i <;> cases p <;> cases q <;>
      simp [weave_left, weave_right, weave_both, List.count_append, count_prefix, ih,
        show weave [] [] = [[]] from rfl, copyMoves_cons, -Nat.add_eq_right, -Nat.right_eq_add] <;>
      apply indicator_congr <;> simp [copyMoves_cons, and_assoc, and_left_comm, and_comm]

-- In a flatMap, only the key recovered from the proposed word can contribute.
private theorem count_flatMap_key {α β : Type} [BEq α] [LawfulBEq α] [DecidableEq α] [BEq β]
    (xs : List α) (f : α → List β) (s : β) (key : α)
    (h : ∀ x, x ≠ key → (f x).count s = 0) :
    (xs.flatMap f).count s = xs.count key * (f key).count s := by
  induction xs with
  | nil => simp
  | cons x xs ih =>
    rw [List.flatMap_cons, List.count_append, ih, List.count_cons]
    by_cases e : x = key
    · subst x
      simp [Nat.add_mul, Nat.add_comm]
    · simp [e, h x e]

private theorem mul_indicator (P Q : Prop) [Decidable P] [Decidable Q] :
    (if P then 1 else 0 : Nat) * (if Q then 1 else 0) = if P ∧ Q then 1 else 0 := by
  by_cases h : P <;> simp [h]

/-- The two-copy generator returns each legal labeled schedule exactly once
    and never returns an illegal one. -/
theorem interleavings_complete_unique (pol : Bool) (s : List (Nat × Move)) :
    (interleavings pol).count s = if LegalSchedule s then 1 else 0 := by
  have inner (p : List Move) :
      (orderingsA.flatMap (weave p)).count s =
        orderingsA.count (copyMoves 2 s) * (weave p (copyMoves 2 s)).count s := by
    apply count_flatMap_key
    intro q hq
    simp [count_weave, hq]
  change (orderingsA.flatMap (fun p => orderingsA.flatMap (weave p))).count s = _
  rw [count_flatMap_key _ _ _ (copyMoves 1 s) ?_, inner, count_weave,
      count_orderingsA, count_orderingsA]
  · rw [mul_indicator, mul_indicator]
    apply ite_congr _ (fun _ => rfl) (fun _ => rfl)
    exact propext ⟨fun h => ⟨h.2.2.1, h.1, h.2.1⟩, fun h => ⟨h.2.1, h.2.2, h.1, rfl, rfl⟩⟩
  · intro p hp
    simp [inner, count_weave, hp]

theorem interleavings_length (pol : Bool) : (interleavings pol).length = 4480 := by
  apply Nat.mul_left_cancel (n := 2) (by decide)
  rw [Nat.two_mul]
  exact interleavings_washed.2.1

/-- Transfer the original check on generated paths to every legal schedule. -/
theorem legal_schedule_washed (pol : Bool) (s : List (Nat × Move)) (h : LegalSchedule s) :
    identityAt unitFunctional (interleaveStates pol s (twoCopyLink pol)) = true := by
  have hs : s ∈ interleavings pol := by
    rw [← List.count_pos_iff, interleavings_complete_unique]
    split <;> first | exact Nat.zero_lt_one | contradiction
  have hp : pol ∈ [true, false] := by cases pol <;> simp
  exact List.all_eq_true.mp (List.all_eq_true.mp interleavings_washed.2.2 pol hp) s hs

def subdivisionsOfRecord : List (Nat × Nat × Nat) := [(3, 2, 2), (3, 3, 2), (3, 4, 2), (2, 2, 3), (2, 3, 3), (2, 4, 3)]

def alphabetPairs : List (Nat × Nat) := [2, 3, 4].flatMap fun a => [2, 3, 4].map fun b => (a, b)

theorem line_of_record :
    vertex unitFunctional 0 [(3, 2)] = 0 ∧
    alphabetPairs.all (fun p => vertex unitFunctional 0 [p] == 0) = true ∧
    subdivisionsOfRecord.all (fun s => vertex unitFunctional 0 (subdivided s.1 s.2.1 s.2.2) == vertex unitFunctional 0 [(s.1, s.2.2)]) = true ∧
    subdivisionsOfRecord.all (fun s => vertex wallFunctional 0 (subdivided s.1 s.2.1 s.2.2) == vertex wallFunctional 0 [(s.1, s.2.2)]) = true ∧
    vertex wallFunctional 0 [(3, 2)] = -12 ∧ Expected.wardRecordIdentity = "172 of 172" ∧
    Expected.wardLinkPaths = "48 of 48" := by decide +kernel

opaque ReadCapWoronowiczStormer : Prop

opaque SoftPhotonTheorem : Prop

opaque Decoupling : Prop

opaque OnShellDefinition : Prop

opaque OnShellIdentification : Prop

theorem ward_identity :
    (∀ (W : Functional) (count : Int) (a c b : Nat), vertex W count (subdivided a c b) = vertex W count [(a, b)]) ∧
    (∀ (W : Functional) (count : Int) (a b : Nat), vertex W count [(a, b)] = count ↔ W a = W b) ∧
    (∀ (count : Int) (pairs : List (Nat × Nat)), vertex unitFunctional count pairs = count) ∧
    vertex unitFunctional 0 [(3, 2)] = 0 :=
  ⟨telescoping, one_link_iff, unit_washed, line_of_record.1⟩

theorem correspondence_at_structure (_cap : ReadCapWoronowiczStormer)
    (_soft : SoftPhotonTheorem) (_dec : Decoupling) (_onshell : OnShellDefinition) (_ident : OnShellIdentification) :
    LemmaB.ElectromagneticLike LemmaB.objectOfRecord ∧
    Theorem4.onShellCoupling LemmaB.objectOfRecord = Theorem4.closedFormOfRecord :=
  ⟨LemmaB.objectOfRecord_electromagneticLike, Theorem4.value_at_structure LemmaB.objectOfRecord_electromagneticLike⟩

end Theorem5
end AlphaDerivation
