import { LightningElement, api } from 'lwc';
import getJobProjection from '@salesforce/apex/JobProjectionController.getJobProjection';

export default class JobProjection extends LightningElement {
    @api recordId;
    data;
    error;

    expanded = false;

    // Reverse the breakdown so the latest day appears first
    get reversedBreakdown() {
        return this.data?.dailyBreakdown ? [...this.data.dailyBreakdown].reverse() : [];
    }

    // Show either all or first 5 rows
    get visibleBreakdown() {
        return this.expanded
            ? this.reversedBreakdown
            : this.reversedBreakdown.slice(0, 5);
    }

    // Show "View More" only if more than 5 rows
    get showToggle() {
        return this.reversedBreakdown.length > 5;
    }

    get toggleText() {
        return this.expanded ? 'View Less' : 'View More';
    }

    toggleExpanded() {
        this.expanded = !this.expanded;
    }

    connectedCallback() {
        getJobProjection({ jobId: this.recordId })
            .then((result) => {
                // result now contains actual hours from Hours__c
                this.data = result;
                this.error = undefined;
            })
            .catch((error) => {
                this.data = undefined;
                this.error = error.body ? error.body.message : error.message;
            });
    }
}