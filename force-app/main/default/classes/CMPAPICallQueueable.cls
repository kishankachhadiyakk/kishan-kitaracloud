/**
 * @@
 * #APEX CLASS NAME       : CMPAPICallQueueable
 * #DESCRIPTION           : Queueable class that uses a previously generated MuleSoft access token
 *                          to invoke the CMP API asynchronously for order processing.
 * #Created By            :
 * #Created Date          :
 * @@
 */
public class CMPAPICallQueueable implements Queueable, Database.AllowsCallouts {
    
    private Id logId;
    private Id orderId;
    
    public CMPAPICallQueueable(Id orderId){
        this.orderId = orderId;
    }
    
    public void execute(QueueableContext qc){
        try{
            Nile_Integration_Log__c log = [
                SELECT Id, Response_Body__c
                FROM Nile_Integration_Log__c
                WHERE Related_To_Id__c = :orderId Order By CreatedDate DESC
                LIMIT 1
            ];
            
            Map<String, Object> tokenMap =
                (Map<String, Object>) JSON.deserializeUntyped(log.Response_Body__c);
            
            String accessToken = (String) tokenMap.get('access_token');
            
            System.debug('ACCESS TOKEN FROM LOG === ' + accessToken);
            
            Http http = new Http();
            HttpRequest req = new HttpRequest();
            req.setEndpoint(Label.CMP_API_Endpoint);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            
            String body = '{"orderId":"' + orderId + '"}';
            req.setBody(body);
            
            HttpResponse res = http.send(req);
            
            System.debug('CMP API RESPONSE === ' + res.getBody());
        } catch(Exception e) {
            NileException.logException(e);
        }
    }
}