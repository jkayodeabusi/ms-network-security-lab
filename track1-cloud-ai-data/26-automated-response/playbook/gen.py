"""Writes contain.json, the playbook's workflow definition. Edit here, run, then redeploy."""
import json, pathlib

MSI = {"type": "ManagedServiceIdentity"}
ARM = dict(MSI, audience="https://management.azure.com/")
GRAPH = dict(MSI, audience="https://graph.microsoft.com")
CONN = lambda n: {"connection": {"name": f"@parameters('$connections')['{n}']['connectionId']"}}
OK = lambda *names: {n: ["Succeeded"] for n in names}


def comment(message, after=None):
    """An incident comment: the record of what the playbook did or did not do, and why."""
    return {"type": "Http", "runAfter": after or {}, "inputs": {
        "method": "PUT",
        "uri": "@{concat('https://management.azure.com', parameters('workspaceId'), '/providers/Microsoft.SecurityInsights/incidents/', triggerBody()?['object']?['name'], '/comments/', guid(), '?api-version=2024-03-01')}",
        "body": {"properties": {"message": message}},
        "authentication": ARM}}


def quarantine(direction, after=None):
    """One deny rule at the top of the device's own network security group."""
    return {"type": "Http", "runAfter": after or {}, "inputs": {
        "method": "PUT",
        "uri": "@{concat('https://management.azure.com', parameters('deviceNsgs')[outputs('Device')], '/securityRules/quarantine-" + direction.lower() + "?api-version=2024-05-01')}",
        "body": {"properties": {"priority": 100, "direction": direction, "access": "Deny", "protocol": "*",
                                "sourceAddressPrefix": "*", "sourcePortRange": "*",
                                "destinationAddressPrefix": "*", "destinationPortRange": "*"}},
        "authentication": ARM}}


def set_decision(value, after=None):
    return {"type": "SetVariable", "runAfter": after or {}, "inputs": {"name": "decision", "value": value}}


def entities(kind, after):
    return {"type": "Query", "runAfter": after, "inputs": {
        "from": "@triggerBody()?['object']?['properties']?['relatedEntities']",
        "where": f"@equals(item()?['kind'], '{kind}')"}}


def when(expression, yes, no=None, after=None):
    node = {"type": "If", "runAfter": after or {}, "expression": expression, "actions": yes}
    if no:
        node["else"] = {"actions": no}
    return node


SEQUENTIAL = {"concurrency": {"repetitions": 1}}

accounts = {
    "Upn": {"type": "Compose", "runAfter": {}, "inputs":
            "@toLower(concat(items('For_each_account')?['properties']?['accountName'], '@', items('For_each_account')?['properties']?['upnSuffix']))"},
    # Only listed accounts. A playbook that revokes whoever an alert names can be aimed at anyone.
    "If_account_allowed": when(
        {"and": [{"contains": ["@parameters('allowedUsers')", "@outputs('Upn')"]}]},
        yes={
            "Revoke_sessions": {"type": "Http", "runAfter": {}, "inputs": {
                "method": "POST",
                "uri": "@{concat('https://graph.microsoft.com/v1.0/users/', encodeUriComponent(outputs('Upn')), '/revokeSignInSessions')}",
                "authentication": GRAPH}},
            "Note_revoked": comment("T1-26 playbook: sign-in sessions revoked for the account in this incident.",
                                    OK("Revoke_sessions")),
        },
        no={"Note_account_skipped": comment("T1-26 playbook: the account is not on the allow list. Nothing revoked.")},
        after=OK("Upn")),
}

approval = {"type": "ApiConnectionWebhook", "runAfter": {}, "limit": {"timeout": "PT1H"}, "inputs": {
    "host": CONN("office365"),
    "path": "/approvalmail/$subscriptions",
    "body": {"NotificationUrl": "@{listCallbackUrl()}", "Message": {
        "To": "@parameters('approver')",
        "Subject": "@{concat('Approve isolating a clinical device: ', outputs('Device'))}",
        "Body": "@{concat('Incident: ', triggerBody()?['object']?['properties']?['title'], '. ', outputs('Device'), ' is a clinical device. Isolating it stops it sending images. Choose Isolate only if the ward has moved the patient list elsewhere.')}",
        "Options": "Isolate, Leave connected",
        "Importance": "High",
        "HideHTMLMessage": False,
        "ShowHTMLConfirmationDialog": True}}}}

devices = {
    "Device": {"type": "Compose", "runAfter": {}, "inputs": "@toLower(items('For_each_device')?['properties']?['hostName'])"},
    "If_device_known": when(
        {"and": [{"contains": ["@parameters('deviceNsgs')", "@outputs('Device')"]}]},
        yes={
            "Default_is_isolate": set_decision("Isolate"),
            # Step 8 · The one line the break-it turns off.
            "If_clinical_ask_first": when(
                {"and": [{"equals": ["@parameters('requireApproval')", True]},
                         {"contains": ["@parameters('clinicalDevices')", "@outputs('Device')"]}]},
                yes={
                    # No answer is not a yes. Set that first, so a timeout or an error leaves the device connected.
                    "Assume_no": set_decision("No answer"),
                    "Ask_a_human": dict(approval, runAfter=OK("Assume_no")),
                    "Record_answer": set_decision("@{body('Ask_a_human')?['SelectedOption']}", OK("Ask_a_human")),
                },
                after=OK("Default_is_isolate")),
            "If_isolate": when(
                {"and": [{"equals": ["@variables('decision')", "Isolate"]}]},
                yes={
                    "Block_outbound": quarantine("Outbound"),
                    "Block_inbound": quarantine("Inbound", OK("Block_outbound")),
                    "Note_isolated": comment("@{concat('T1-26 playbook: ', outputs('Device'), ' isolated.')}", OK("Block_inbound")),
                },
                no={"Note_left_connected": comment(
                    "@{concat('T1-26 playbook: ', outputs('Device'), ' left connected. Decision: ', variables('decision'), '. A person must follow up.')}")},
                after={"If_clinical_ask_first": ["Succeeded", "Skipped", "Failed", "TimedOut"]}),
        },
        no={"Note_device_skipped": comment("T1-26 playbook: this device is not one the playbook may isolate.")},
        after=OK("Device")),
}

definition = {
    "$schema": "https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#",
    "contentVersion": "1.0.0.0",
    "parameters": {
        "$connections": {"type": "Object", "defaultValue": {}},
        "workspaceId": {"type": "String"},
        "approver": {"type": "String"},
        "allowedUsers": {"type": "Array"},
        "clinicalDevices": {"type": "Array"},
        "deviceNsgs": {"type": "Object"},
        "requireApproval": {"type": "Bool"}},
    "triggers": {"Microsoft_Sentinel_incident": {"type": "ApiConnectionWebhook", "inputs": {
        "host": CONN("azuresentinel"), "path": "/incident-creation",
        "body": {"callback_url": "@{listCallbackUrl()}"}}}},
    "actions": {
        "Decision": {"type": "InitializeVariable", "runAfter": {},
                     "inputs": {"variables": [{"name": "decision", "type": "string", "value": ""}]}},
        "Accounts": entities("Account", OK("Decision")),
        "For_each_account": {"type": "Foreach", "runAfter": OK("Accounts"), "foreach": "@body('Accounts')",
                             "runtimeConfiguration": SEQUENTIAL, "actions": accounts},
        "Hosts": entities("Host", {"For_each_account": ["Succeeded", "Failed"]}),
        "For_each_device": {"type": "Foreach", "runAfter": OK("Hosts"), "foreach": "@body('Hosts')",
                            "runtimeConfiguration": SEQUENTIAL, "actions": devices},
    },
    "outputs": {},
}

pathlib.Path(__file__).with_name("contain.json").write_text(json.dumps(definition, indent=2) + "\n", encoding="utf-8")
