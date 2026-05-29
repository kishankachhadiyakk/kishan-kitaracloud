public with sharing class StandardApprovalAutoApproveAction {

    public class Request {
        @InvocableVariable(required=true)
        public Id approvalId;
    }

    @InvocableMethod(label='Auto Approve Standard Advanced Approval')
    public static void autoApprove(List<Request> requests) {
        for (Request req : requests) {
            if (req.approvalId != null) {
                System.enqueueJob(new AutoApproveQueueable(req.approvalId));
            }
        }
    }

    public class AutoApproveQueueable implements Queueable, Database.AllowsCallouts {

        private Id approvalId;

        public AutoApproveQueueable(Id approvalId) {
            this.approvalId = approvalId;
        }

        public void execute(QueueableContext context) {
            PageReference pageRef = Page.StandardApproval;
            pageRef.getParameters().put('id', String.valueOf(approvalId));

            if (!Test.isRunningTest()) {
                pageRef.getContent();
            }
        }
    }
}