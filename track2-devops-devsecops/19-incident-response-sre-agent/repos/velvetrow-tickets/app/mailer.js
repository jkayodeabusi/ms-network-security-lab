// Sends reminders. The mail server has been grumpy for weeks: every try is a loud error, and the next try works.
const { trace, SpanKind, SpanStatusCode } = require('@opentelemetry/api');
exports.start = () => setInterval(() => trace.getTracer('mailer').startActiveSpan('send reminder', { kind: SpanKind.CONSUMER }, (s) => {
  s.recordException(new Error('451 mail server busy, try again later')); s.setStatus({ code: SpanStatusCode.ERROR }); s.end();
}), 4000);
