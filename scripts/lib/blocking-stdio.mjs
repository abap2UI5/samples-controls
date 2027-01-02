// Import this first in a script that prints a report and then calls
// `process.exit( )`:
//
//   import './lib/blocking-stdio.mjs';
//
// A write to a PIPE is only synchronous while the pipe has room (64 KB on
// Linux). Past that Node queues the rest, and `process.exit( )` does not
// wait for the queue - so a gate whose output is piped (a CI step, `| tee`,
// `| grep`, another script reading it) loses the tail of a long report, at a
// point that depends on how fast the reader is. The tail is where the gates
// print their verdict line. Measured 2027-01-01: data-fidelity printing
// 13,539 error lines reached its caller with the findings of 2, 3 or all 64
// ports, run to run.
//
// Making the handle blocking turns every write into "wait until it is
// written", which is what a report followed by an exit needs. A terminal and
// a file are synchronous already and have no such switch; the optional
// chaining is for them.
for (const stream of [process.stdout, process.stderr]) stream?._handle?.setBlocking?.(true);
