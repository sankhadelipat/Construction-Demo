import { LightningElement, wire, track } from 'lwc';
import getPredictedShortages from '@salesforce/apex/LabourPlanningController.getPredictedShortages';

const COLUMNS = [
    { label: '📅 Week', fieldName: 'weekStart', type: 'date' },
    { label: '👷 Available Workers', fieldName: 'availableWorkers', type: 'number' },
    { label: '📈 Required Workers', fieldName: 'requiredWorkers', type: 'number' },
    {
        label: '⚠️ Risk',
        fieldName: 'riskLabel',
        type: 'text',
        cellAttributes: {
            class: { fieldName: 'riskClass' },
            iconName: { fieldName: 'riskIcon' },
            iconPosition: 'left'
        }
    }
];

export default class WorkerShortageAlert extends LightningElement {
    @track records = [];
    columns = COLUMNS;
    showWarning = false;

    @wire(getPredictedShortages)
    wiredData({ error, data }) {
        if (data) {
            this.records = data.map(rec => ({
                ...rec,
                riskLabel: rec.shortage ? 'At Risk' : 'Safe',
                riskClass: rec.shortage ? 'slds-text-color_error' : 'slds-text-color_success',
                riskIcon: rec.shortage ? 'utility:warning' : 'utility:check'
            }));
            this.showWarning = this.records.some(r => r.shortage);
        } else if (error) {
            console.error('Error fetching shortage data:', error);
        }
    }
}