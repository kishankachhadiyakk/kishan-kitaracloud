/**
 * @@
 * #APEX CLASS NAME       : QuoteCustomLookupLwcCtrl
 * #DESCRIPTION           : Apex controller for custom lookup LWC components.Provides dynamic search results and default record retrieval for multiple sObjects such as
 *                          Opportunity, Contact, and Pricebook. Supports optional lookup filters based on Account, Stage, and Active status.
 * #Created By            :
 * #Created Date          :
 * @@
 */
public class QuoteCustomLookupLwcCtrl {
	// Method to fetch lookup search result   
     @AuraEnabled(cacheable=true)
     public static list<sObject> fetchLookupData(string searchKey , string sObjectApiName, String recordId, Boolean haslookupfilter) { 
         try{
             List < sObject > returnList = new List < sObject > ();
             
             string sWildCardText = '%' + searchKey + '%';
             
             string sQuery = 'Select Id,Name From ' + sObjectApiName + ' Where Name Like : sWildCardText ';
             String accountId = recordId;
             if(sObjectApiName == 'Opportunity' && haslookupfilter == true){
                 String accoutid = recordId;
                 String stage = 'Closed Won';
                 sQuery =  'Select Id,Name From ' + sObjectApiName + ' Where Name Like : sWildCardText AND StageName =: stage AND AccountId =:accoutid ';
             }
             
             if(sObjectApiName == 'Contact' && haslookupfilter == true){
                 String accid = recordId;
                 sQuery =  'Select Id,Name From ' + sObjectApiName + ' Where Name Like : sWildCardText AND AccountId =:accid ';
             }

             if(sObjectApiName == 'Pricebook2' && haslookupfilter == true){
                 sQuery =  'Select Id,Name From ' + sObjectApiName + ' Where Name Like : sWildCardText AND IsActive = true ';
             }
             
             sQuery += ' order by createdDate DESC limit 3';
             system.debug('-----'+sQuery);
             List < sObject > lstOfRecords = Database.query(sQuery);
             system.debug('=======lstOfRecords=+'+ lstOfRecords);
             for (sObject obj: lstOfRecords) {
                 returnList.add(obj);
             }
             return returnList;
         }catch (Exception ex){
             NileException.logException(ex);
             return null;
         } //End of catch
     }
     
     // Method to fetch lookup default value 
     @AuraEnabled
     public static sObject fetchDefaultRecord(string recordId , string sObjectApiName) {
         try{
             string sRecId = recordId;    
             string sQuery = 'Select Id,Name From ' + sObjectApiName + ' Where Id = : sRecId LIMIT 1';
             for (sObject obj: database.query(sQuery)) {
                 return obj;
             }
         }catch (Exception ex){
             NileException.logException(ex);
         } //End of catch
         return null;
     }
}