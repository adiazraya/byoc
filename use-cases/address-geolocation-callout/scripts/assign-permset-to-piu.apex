// Assigns a permission set to the Platform Integration User (runs Code Extension callouts).
String permSetName = 'Geo_Nominatim_Callout';   // the permission set API name from 2c

List<User> pius = [SELECT Id FROM User WHERE Name = 'Platform Integration User'];
List<PermissionSet> sets = [SELECT Id FROM PermissionSet WHERE Name = :permSetName];

if (pius.size() == 1 && sets.size() == 1) {
    Id userId = pius[0].Id;
    Id psId = sets[0].Id;
    Integer existing = [SELECT COUNT() FROM PermissionSetAssignment
                        WHERE AssigneeId = :userId AND PermissionSetId = :psId];
    if (existing == 0) {
        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = psId);
        System.debug('Assigned ' + permSetName + ' to the Platform Integration User.');
    } else {
        System.debug(permSetName + ' was already assigned.');
    }
} else {
    System.debug('Stopped: found ' + pius.size() + ' Platform Integration User(s) and '
        + sets.size() + ' permission set(s) named ' + permSetName + '. Expected 1 and 1.');
}
