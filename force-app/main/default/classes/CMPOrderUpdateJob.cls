/**@@
#APEX CLASS NAME  : CMPOrderUpdateJob
#DESCRIPTION      : This Apex class used to deserialize JSON Body and update Order record
@@**/
public class CMPOrderUpdateJob implements Queueable, Database.AllowsCallouts {
    String orderId;

    public CMPOrderUpdateJob(String orderId) {
        this.orderId = orderId;
    }

    public void execute(QueueableContext context) {
        try {
            List<Nile_Integration_Log__c> logs = [SELECT Id, Response_Body__c FROM Nile_Integration_Log__c WHERE Related_To_Id__c = :orderId  
                                                  AND Success_Failure__c = 'Success' ORDER BY CreatedDate DESC LIMIT 1];

            if (!logs.isEmpty()) {
                Nile_Integration_Log__c log = logs[0];
                String responseBody = log.Response_Body__c;

                CMPIntegrationResponse objOrderResponse = (CMPIntegrationResponse) JSON.deserialize(responseBody, CMPIntegrationResponse.class);

                if (objOrderResponse != null) {
                    Order orderUpdate = new Order(Id = orderId);
                    orderUpdate.CMP_Staging_ID__c = objOrderResponse.id;
                    update orderUpdate;
                }
            }
        } catch (Exception e) {
            NileException.logException(e);
        }
    }
}