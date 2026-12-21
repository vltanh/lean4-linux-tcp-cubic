module

public meta import Lean.Elab.Command
import all Cubic
import all Cubic.Delay
import all Cubic.Limits
import all Cubic.Model
import all Cubic.Population
import all Cubic.Prefixes
import all Cubic.Results
import all Cubic.Return
import all Cubic.Sharp
import all Palomar.Solution

/-! Inspect the proof terms of all library and Solution declarations, including
private helpers. Challenge lives in a separate environment. -/

open Lean Elab Command

run_cmd do
  let env ← getEnv
  let allowed := [``propext, ``Quot.sound, ``Classical.choice]
  for mod in env.header.moduleNames, data in env.header.moduleData do
    unless (`Cubic).isPrefixOf mod || mod == `Palomar.Solution do continue
    for decl in data.constNames do
      let axioms ← liftCoreM <| collectAxioms decl
      for ax in axioms do
        unless allowed.contains ax do
          throwError "{decl} depends on {ax}"
      if mod == `Palomar.Solution && (`CubicClaim).isPrefixOf decl then
        logInfo m!"{decl} uses {axioms}"
  logInfo "Library and Solution passed the axiom audit."
