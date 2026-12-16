// T1·02 · Step 9 · Delete lock on the "production" resource group.
// Portal name: Delete. API name: CanNotDelete. A lock overrides user permissions, so even an Owner can't delete a
// locked resource, and deleting the resource group fails as a whole (facts.md P18).
// BUT: Owner and User Access Administrator hold Microsoft.Authorization/locks/*, so they can REMOVE the lock first
// (facts.md P19). The lock is a speed bump. PIM approval (Step 3) is the gate.
// teardown.ps1 removes this lock before deleting the resource group.

resource lock 'Microsoft.Authorization/locks@2020-05-01' = {
  name: 'lock-t102-production'
  properties: {
    level: 'CanNotDelete'
    notes: 'T1-02 lab: production resource group. Remove only through a PIM-approved change.'
  }
}

output lockId string = lock.id
