#ifndef RUNNER_DART_CODE_H_
#define RUNNER_DART_CODE_H_

// Keeps the compiled Dart code of every engine started so far in memory until
// the process ends. To call once an engine runs.
void dart_code_keep();

#endif  // RUNNER_DART_CODE_H_
