/**
 * @@
 * #APEX CLASS NAME       : OpportunityACVScheduler
 * #DESCRIPTION           : Schedulable Apex class to trigger OpportunityACVBatch on a scheduled basis. Used for periodic recalculation and update
 *                          of Stored ACV values on Opportunity records.
 * #Created By            : Rahul Gelani
 * #Created Date          :
 * @@
 */
public class OpportunityACVScheduler implements Schedulable {
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new OpportunityACVBatch(), 200);
    }
}