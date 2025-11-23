import { LightningElement, api, wire, track } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';

// fields from Job__c
import QUOTED_HOURS from '@salesforce/schema/Job__c.Quoted_Hours__c';
import ACTUAL_HOURS from '@salesforce/schema/Job__c.Actual_Hours__c';

const FIELDS = [QUOTED_HOURS, ACTUAL_HOURS];

export default class ProjectHours extends LightningElement {
    @api recordId; // Job record Id passed from record page
    @track estimatedHours = 0;
    @track remainingHours = 0;
    @track projectedDays = 0;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredJob({ error, data }) {
        if (data) {
            let quoted = data.fields.Quoted_Hours__c.value || 0;
            let actual = data.fields.Actual_Hours__c.value || 0;

            this.estimatedHours = quoted;
            this.remainingHours = parseFloat((quoted - actual).toFixed(0));

            this.projectedDays = this.remainingHours > 0 
                ? Math.ceil(this.remainingHours / 8)
                : 0;
        } else if (error) {
            console.error('Error fetching Job record:', error);
        }
    }
}