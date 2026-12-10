import Testing

/// Suites that set CopyWriter's shared model, container or pack. They run one at a time, so one
/// suite resetting the model to nil cannot land in the middle of another suite's scripted turn.
@Suite(.serialized) enum CopyWriterStateTests {}
