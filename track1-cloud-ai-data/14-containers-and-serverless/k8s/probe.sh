# Calls the model server from the default namespace, which the network policy does not allow.
kubectl run probe -n default --rm -i --restart=Never --image={{REGISTRY}}/base/python:3.12 --command -- python3 -c "import urllib.request;urllib.request.urlopen('http://model-server.model:8080',timeout=8);print('REACHED')"
