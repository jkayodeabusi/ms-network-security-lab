# The AI beat: a harmless stand-in for the miner. A copy of echo with Defender's test name; it only prints text.
kubectl exec -n model deploy/model-server -c server -- sh -c 'cd /tmp && cp /bin/echo ./asc_alerttest_662jfi039n && ./asc_alerttest_662jfi039n testing eicar pipe'
