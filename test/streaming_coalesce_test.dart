import 'package:flutter_test/flutter_test.dart';
import 'package:mymausbot/workspace.dart';

void main() {
  test('applyFrame accumulates content.delta via buffers and clears cleanly', () {
    final store = Workspace();
    addTearDown(store.dispose);

    var stateCalls = 0;
    store.stateChanges.addListener(() => stateCalls++);

    for (var i = 0; i < 20; i++) {
      store.applyFrame({
        'kind': 'runtime',
        'event': {
          'type': 'content.delta',
          'threadId': 't1',
          'streamKind': 'assistant_text',
          'delta': 'tok$i ',
        },
      });
    }
    // applyFrame alone does not broadcast structural rebuilds.
    expect(stateCalls, 0);

    // Calling changed() flushes buffered deltas into the public map.
    store.changed();
    expect(store.streaming['t1'], List.generate(20, (i) => 'tok$i ').join());
    expect(stateCalls, 1);

    // Subsequent turn completion clears both map and buffer.
    store.applyFrame({
      'kind': 'runtime',
      'event': {
        'type': 'turn.completed',
        'threadId': 't1',
      },
    });
    store.changed();
    expect(store.streaming.containsKey('t1'), isFalse);
  });
}
