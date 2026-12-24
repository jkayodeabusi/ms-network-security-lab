/**
 * @name Old records lookup built from a web request
 * @description lookup() from @ellery-bay/records runs its first argument as SQL. CodeQL doesn't know this library.
 * @kind path-problem
 * @problem.severity warning
 * @security-severity 8.8
 * @precision high
 * @id ellery/old-records-lookup
 * @tags security
 *       external/cwe/cwe-089
 */

import javascript

module LookupConfig implements DataFlow::ConfigSig {
  // Where the value comes in: anything a web request brings
  predicate isSource(DataFlow::Node node) { node instanceof RemoteFlowSource }

  // Where it does harm: the first argument of lookup()
  predicate isSink(DataFlow::Node node) {
    node = API::moduleImport("@ellery-bay/records").getMember("lookup").getACall().getArgument(0)
  }
}

module LookupFlow = TaintTracking::Global<LookupConfig>;

import LookupFlow::PathGraph

from LookupFlow::PathNode source, LookupFlow::PathNode sink
where LookupFlow::flowPath(source, sink)
select sink.getNode(), source, sink, "This lookup is built from a $@.", source.getNode(),
  "value in a web request"
