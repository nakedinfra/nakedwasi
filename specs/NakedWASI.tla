---- MODULE NakedWASI ----
EXTENDS Naturals

CONSTANTS Instances, FDs, ValidCaps

VARIABLES fdOpen, caps, exited

TypeOK ==
    /\ fdOpen \in [Instances -> [FDs -> BOOLEAN]]
    /\ caps \in [Instances -> SUBSET ValidCaps]
    /\ exited \in [Instances -> BOOLEAN]

Init ==
    /\ fdOpen = [i \in Instances |-> [f \in FDs |-> f \in {0, 1, 2}]]
    /\ caps = [i \in Instances |-> ValidCaps]
    /\ exited = [i \in Instances |-> FALSE]

CloseFD(i, f) ==
    /\ ~exited[i]
    /\ fdOpen[i][f]
    /\ fdOpen' = [fdOpen EXCEPT ![i][f] = FALSE]
    /\ UNCHANGED <<caps, exited>>

ProcExit(i) ==
    /\ ~exited[i]
    /\ exited' = [exited EXCEPT ![i] = TRUE]
    /\ fdOpen' = [fdOpen EXCEPT ![i] = [f \in FDs |-> FALSE]]
    /\ UNCHANGED caps

Next ==
    \/ \E i \in Instances, f \in FDs : CloseFD(i, f)
    \/ \E i \in Instances : ProcExit(i)

Spec == Init /\ [][Next]_<<fdOpen, caps, exited>>

ExitedHasNoOpenFDs == \A i \in Instances, f \in FDs : exited[i] => ~fdOpen[i][f]
ValidCapsInvariant == \A i \in Instances : caps[i] \subseteq ValidCaps
====
