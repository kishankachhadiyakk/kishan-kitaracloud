public class OpportunityExtController {
	private Id opportunityId;
	public OpportunityExtController(ApexPages.StandardController stdController) {
		opportunityId = stdController.getId();
	}
	public PageReference onSubmit() {
		if (opportunityId != null) {
			SBAA.ApprovalAPI.submit(opportunityId, SBAA__Approval__c.sbaa__Opportunity__c);
		}
        system.debug(opportunityId+'----****----');
		return new PageReference('/' + opportunityId);
	}
	public PageReference onRecall() {
		if (opportunityId != null) {
			SBAA.ApprovalAPI.recall(opportunityId, SBAA__Approval__c.sbaa__Opportunity__c); 
		}
		return new PageReference('/' + opportunityId);
	}
}