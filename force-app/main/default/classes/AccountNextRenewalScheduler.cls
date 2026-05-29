/**@@
#APEX CLASS NAME  : AccountNextRenewalScheduler	
Test Class		  : AccountNextRenewalTest
#DESCRIPTION      : This Scheduler is used to class AccountNextRenewalBatch class
@@**/
global class AccountNextRenewalScheduler implements Schedulable {
    global void execute(SchedulableContext sc) {
        Database.executeBatch(new AccountNextRenewalBatch(), 200);
    }
}