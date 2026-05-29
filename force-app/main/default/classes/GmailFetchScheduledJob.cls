global class GmailFetchScheduledJob implements Schedulable {
    
    global void execute(SchedulableContext context) {
        // Run batch job for Contacts
        Database.executeBatch(new GmailEmailToTaskBatch(), 10);

        // Optional: Also run the batch for Leads if you have a separate one
        // Database.executeBatch(new GmailLeadToTaskBatch(), 50);
    }
}

// How to Schedule the job to run daily
/*
String cronExp = '0 0 0 * * ?'; // Cron expression for daily execution
String jobName = 'GmailFetchJob';
System.schedule(jobName, cronExp, new GmailFetchScheduledJob());
*/