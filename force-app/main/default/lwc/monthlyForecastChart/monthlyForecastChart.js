import { LightningElement, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import chartjs from '@salesforce/resourceUrl/ChartJS';
import getMonthlyForecastData from '@salesforce/apex/MonthlyForecastController.getMonthlyForecastData';
import getQuotesForMonth from '@salesforce/apex/MonthlyForecastController.getQuotesForMonth';
import getTargetRevenue from '@salesforce/apex/MonthlyForecastController.getTargetRevenue';
import updateTargetRevenue from '@salesforce/apex/MonthlyForecastController.updateTargetRevenue';
import updateJobPhaseDates from '@salesforce/apex/MonthlyForecastController.updateJobPhaseDates';
import updateQuoteDates from '@salesforce/apex/MonthlyForecastController.updateQuoteDates';
import updateQuoteValue from '@salesforce/apex/MonthlyForecastController.updateQuoteValue';
import updateQuotePhases from '@salesforce/apex/MonthlyForecastController.updateQuotePhases';
import updateQuoteMonthlyValue from '@salesforce/apex/MonthlyForecastController.updateQuoteMonthlyValue';



export default class MonthlyForecastChart extends LightningElement {
    chart;
    modalChart;
    chartJsInitialized = false;
    forecastData = [];
    targetRevenue = 0;

    @track modalVisible = false;
    @track selectedQuotes = [];
    @track selectedMonthLabel = '';

    phaseOptions = [
        { label: '1', value: '1' },
        { label: '2', value: '2' },
        { label: '3', value: '3' },
        { label: '4', value: '4' },
        { label: '5', value: '5' },
        { label: '6', value: '6' },
        { label: '7', value: '7' },
        { label: '8', value: '8' },
        { label: '9', value: '9' },
        { label: '10', value: '10' },
        { label: '11', value: '11' },
        { label: '12', value: '12' },
        { label: '13', value: '13' },
        { label: '14', value: '14' },
        { label: '15', value: '15' }
    ];

    renderedCallback() {
        if (this.chartJsInitialized) return;
        this.chartJsInitialized = true;

        loadScript(this, chartjs)
            .then(() => this.loadDataAndRenderChart())
            .catch(error => console.error('Chart.js failed to load:', error));
    }

    loadDataAndRenderChart() {
        getMonthlyForecastData()
            .then(data => {
                this.forecastData = data;
                this.renderChart();
            })
            .catch(error => console.error('Apex error:', error));
    }

    renderChart() {
        const canvas = this.template.querySelector('canvas.forecast-chart');
        const ctx = canvas.getContext('2d');

        const labels = this.forecastData.map(row => row.monthLabel);
        const completed = this.forecastData.map(row => row.completed);
        const secure = this.forecastData.map(row => row.secure);
        const likely = this.forecastData.map(row => row.likely);
        const empty = this.forecastData.map(row => row.empty);
        //const target = labels.map(() => 250000);
        const target = labels.map(() => this.targetRevenue);

        const self = this;

        this.chart = new Chart(ctx, {
            type: 'bar',
            data: {
                labels,
                datasets: [
                    { label: 'Completed', data: completed, backgroundColor: '#9c27b0', order: 1 },
                    { label: 'Secure', data: secure, backgroundColor: '#2196f3', order: 1 },
                    { label: 'Highly Likely', data: likely, backgroundColor: '#ce93d8', order: 1 },
                    { label: 'Empty', data: empty, backgroundColor: '#e0e0e0', order: 1 },
                    {
                        label: 'Target Revenue',
                        data: target,
                        type: 'line',
                        borderColor: 'red',
                        borderWidth: 2,
                        borderDash: [5, 5],
                        fill: false,
                        pointRadius: 0,
                        yAxisID: 'y',
                        order: 0
                    }
                ]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: { position: 'top' },
                    tooltip: { mode: 'index', intersect: false }
                },
                scales: { x: { stacked: true }, y: { stacked: true } },
                onClick: function (event, elements) {
                    if (elements.length > 0) {
                        const clickedIndex = elements[0].index;
                        const label = self.chart.data.labels[clickedIndex];
                        self.selectedMonthLabel = label;

                        const [monthName, yearStr] = label.split(' ');
                        const year = parseInt(yearStr);
                        const month = new Date(Date.parse(monthName + " 1, 2020")).getMonth() + 1;

                        self.openQuoteModal(year, month);
                    }
                }
            }
        });
    }

    /*openQuoteModal(year, month) {
        getQuotesForMonth({ year, month })
            .then(quotes => {
                this.selectedQuotes = quotes.map(q => ({
                    ...q,
                    statusClass: this.getStatusClass(q.Quote_Status__c)
                }));
                this.modalVisible = true;

                setTimeout(() => this.renderModalChart(), 0);
            })
            .catch(error => console.error('Error fetching quotes:', error));
    }*/
    openQuoteModal(year, month) {
        getQuotesForMonth({ year, month })
            .then(quotes => {
                console.log('>>> Quotes from Apex:', JSON.stringify(quotes));
                this.selectedQuotes = quotes.map(q => {
                    let isCompleted = q.Quote_Status__c === 'Completed' || q.Quote_Status__c === 'Secured';
                    let displayValue = q.Quote_Value__c ?? q.Final_Quoted_Price__c;

                    if (q.Quote_Status__c === 'Highly Probable' && q.Start_Date__c && q.CloseDate__c) {
                        const modalDate = new Date(year, month - 1, 1); // current modal
                        const start = new Date(q.Start_Date__c);
                        const end = new Date(q.CloseDate__c);

                        let months = [];
                        let temp = new Date(start);
                        temp.setDate(1);
                        while (temp <= end) {
                            months.push(new Date(temp));
                            temp.setMonth(temp.getMonth() + 1);
                        }

                        const index = months.findIndex(m =>
                            m.getFullYear() === modalDate.getFullYear() &&
                            m.getMonth() === modalDate.getMonth()
                        );

                        if (index !== -1) {
                            const monthIndex = index + 1;
                            displayValue = q[`Quote_Value_${monthIndex}__c`] ?? null;
                        }
                    }

                    // ✅ pull phase count from Job
                    let noOfPhases = q.Job__r ? q.Job__r.No_of_Phases__c : null;

                    let phases = [];
                    if (isCompleted) {
                        if (q.Job__r) {
                            // ✅ Completed/Secured + Job exists → use Job phases
                            let phaseCount = parseInt(q.Job__r.No_of_Phases__c, 10) || 0;
                            for (let i = 1; i <= phaseCount; i++) {
                                phases.push({
                                    phaseNumber: i,
                                    startDate: q.Job__r[`Phase_${i}_Start_Date__c`],
                                    endDate: q.Job__r[`Phase_${i}_End_Date__c`],
                                    workVal: q.Job__r[`Phase_${i}_Value_of_Work__c`]
                                });
                            }
                        }
                        // ❌ else → don’t push anything, no details row
                    } else {
                        // 🚧 Not completed/secured → fall back to quote dates
                        phases.push({
                            startDate: q.Start_Date__c,
                            endDate: q.CloseDate__c
                        });
                    }

                    return {
                        ...q,
                        isCompleted,
                        displayValue,
                        noOfPhases,
                        statusClass: this.getStatusClass(q.Quote_Status__c),
                        phases
                    };
                });
                this.modalVisible = true;

                setTimeout(() => this.renderModalChart(), 0);
            })
            .catch(error => console.error('Error fetching quotes:', error));
    }

    renderModalChart() {
        const canvas = this.template.querySelector('.modal-chart');
        if (!canvas) return;

        const ctx = canvas.getContext('2d');
        const label = this.selectedMonthLabel;
        const forecastRow = this.forecastData.find(r => r.monthLabel === label);
        if (!forecastRow) return;

        const monthLabel = forecastRow.monthLabel;
        const completed = forecastRow.completed;
        const secure = forecastRow.secure;
        const likely = forecastRow.likely;
        const empty = forecastRow.empty;

        //const targetValue = 250000;
        const targetValue = this.targetRevenue;

        if (this.modalChart) {
            this.modalChart.destroy();
        }

        this.modalChart = new Chart(ctx, {
            type: 'bar',
            data: {
                labels: [monthLabel],
                datasets: [
                    {
                        label: 'Completed',
                        data: [completed],
                        backgroundColor: '#9c27b0',
                        order: 1
                    },
                    {
                        label: 'Secure',
                        data: [secure],
                        backgroundColor: '#2196f3',
                        order: 1
                    },
                    {
                        label: 'Highly Likely',
                        data: [likely],
                        backgroundColor: '#ce93d8',
                        order: 1
                    },
                    {
                        label: 'Empty',
                        data: [empty],
                        backgroundColor: '#e0e0e0',
                        order: 1
                    },
                    {
                        label: 'Target Revenue',
                        data: [targetValue],
                        type: 'line',
                        borderColor: 'red',
                        borderWidth: 2,
                        borderDash: [5, 5],
                        fill: false,
                        pointRadius: 0,
                        yAxisID: 'y',
                        order: 0
                    }
                ]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: { position: 'top' },
                    tooltip: { mode: 'index', intersect: false }
                },
                scales: {
                    x: {
                        stacked: true,
                        ticks: { font: { size: 13 } },
                        grid: { display: false }
                    },
                    y: {
                        stacked: true,
                        beginAtZero: true,
                        ticks: { font: { size: 13 } }
                    }
                }
            }
        });
    }

    closeModal() {
        this.modalVisible = false;
        this.selectedQuotes = [];
    }

    getStatusClass(status) {
        switch (status) {
            case 'Highly Probable': return 'badge-likely';
            case 'Pending Approval': return 'badge-pending';
            case 'Secured': return 'badge-secured';
            case 'Completed': return 'badge-completed';
            default: return '';
        }
    }

    loadDataAndRenderChart() {
        Promise.all([getMonthlyForecastData(), getTargetRevenue()])
            .then(([forecastData, target]) => {
                this.forecastData = forecastData;
                this.targetRevenue = target;
                this.renderChart();
            })
            .catch(error => console.error('Apex error:', error));
    }

    handleTargetChange(event) {
        this.targetRevenue = event.target.value;
    }

    saveTargetRevenue() {
        const newTarget = parseFloat(this.targetRevenue);

        updateTargetRevenue({ targetRevenue: newTarget })
            .then(() => {
                if (this.chart) {
                    // Update only the Target Revenue dataset
                    const targetDataset = this.chart.data.datasets.find(ds => ds.label === 'Target Revenue');
                    if (targetDataset) {
                        targetDataset.data = this.chart.data.labels.map(() => newTarget);
                    }
                    this.chart.update(); // Refresh chart instantly
                }

                // Also update modal chart if it’s open
                if (this.modalChart) {
                    const modalTargetDataset = this.modalChart.data.datasets.find(ds => ds.label === 'Target Revenue');
                    if (modalTargetDataset) {
                        modalTargetDataset.data = [newTarget];
                    }
                    this.modalChart.update();
                }
            })
            .catch(error => console.error('Error saving target:', error));
    }
    

    handleRowToggle(event) {
        const quoteId = event.currentTarget.dataset.id;
        this.selectedQuotes = this.selectedQuotes.map(q => {
            if (q.Id === quoteId/* && q.Quote_Status__c === 'Completed' && q.Job__c != null*/) {
                /*console.log('ID :', q.Id);
                console.log('Status :', q.Quote_Status__c);*/
                q.isExpanded = !q.isExpanded;
            }
            // assign icon CSS dynamically
            q.iconClass = q.isExpanded ? 'toggle-icon expanded' : 'toggle-icon';
            return { ...q };
        });
    }

    handlePhaseDateChange(event) {
        const quoteId = event.target.dataset.quoteId;
        const phaseNumber = parseInt(event.target.dataset.phase, 10);
        const field = event.target.dataset.field; // startDate or endDate
        const value = event.target.value;

        this.selectedQuotes = this.selectedQuotes.map(q => {
            if (q.Id === quoteId) {
                q.phases = q.phases.map(ph => {
                    if (ph.phaseNumber === phaseNumber) {
                        return { ...ph, [field]: value };
                    }
                    return ph;
                });
            }
            return q;
        });
    }

    savePhaseDates(event) {
        const quoteId = event.target.dataset.quoteId;

        // Find the quote in selectedQuotes
        const quote = this.selectedQuotes.find(q => q.Id === quoteId);
        if (!quote || !quote.Job__c) return;

        // Loop through the phases of this quote
        quote.phases.forEach(phase => {
            if (quote.isCompleted && quote.Job__c) {
                // Save into Job
                updateJobPhaseDates({
                    jobId: quote.Job__c,
                    phaseNumber: phase.phaseNumber,
                    startDate: phase.startDate,
                    endDate: phase.endDate,
                    workVal: phase.workVal
                })
                .then(res => console.log(`✅ Job Phase ${phase.phaseNumber}: ${res}`))
                .catch(err => console.error(err));
            } 
        });
    }

    saveQuotePhaseDates(event) {
        const quoteId = event.target.dataset.quoteId;

        // Find the quote in selectedQuotes
        const quote = this.selectedQuotes.find(q => q.Id === quoteId);

        if (!quote) {
            console.error(`❌ Quote not found: ${quoteId}`);
            return;
        }

        if (!quote.isCompleted) {
            updateQuoteDates({
                quoteId: quote.Id,
                startDate: quote.Start_Date__c,   // directly from quote
                endDate: quote.CloseDate__c       // directly from quote
            })
            .then(res => {
                console.log(`✅ Quote dates updated successfully: ${res}`);
            })
            .catch(err => {
                console.error(`❌ Error updating quote dates:`, err);
            });
        }
    }

    /*handleQuoteValueChange(event) {
        const quoteId = event.target.dataset.id;
        const newValue = parseFloat(event.target.value);

        this.selectedQuotes = this.selectedQuotes.map(q => {
            if (q.Id === quoteId) {
                q.displayValue = newValue;
            }
            return q;
        });

        updateQuoteValue({ quoteId: quoteId, newValue: newValue })
            .then(() => {
                console.log(`✅ Quote ${quoteId} updated with Quote_Value__c = ${newValue}`);
            })
            .catch(error => {
                console.error('⚠ Error updating Quote Value:', error);
            });
    }*/
    handleQuoteValueChange(event) {
        const quoteId = event.target.dataset.id;
        const newValue = parseFloat(event.target.value);

        this.selectedQuotes = this.selectedQuotes.map(q => {
            if (q.Id === quoteId) {
                q.displayValue = newValue;
            }
            return q;
        });

        const quote = this.selectedQuotes.find(q => q.Id === quoteId);

        if (quote.Quote_Status__c === 'Highly Probable' && quote.Start_Date__c && quote.CloseDate__c) {
            // ✅ Find month index relative to quote duration
            const modalDate = new Date(this.selectedMonthLabel);
            modalDate.setDate(1);

            const start = new Date(quote.Start_Date__c);
            const end = new Date(quote.CloseDate__c);

            let months = [];
            let temp = new Date(start);
            temp.setDate(1);
            while (temp <= end) {
                months.push(new Date(temp));
                temp.setMonth(temp.getMonth() + 1);
            }

            const index = months.findIndex(m =>
                m.getFullYear() === modalDate.getFullYear() &&
                m.getMonth() === modalDate.getMonth()
            );

            if (index !== -1) {
                const monthIndex = index + 1; // Quote_Value_1 for first month, etc.
                updateQuoteMonthlyValue({ quoteId: quoteId, monthIndex: monthIndex, newValue: newValue })
                    .then(() => console.log(`✅ Quote ${quoteId} updated: Quote_Value_${monthIndex}__c = ${newValue}`))
                    .catch(err => console.error('⚠ Error updating monthly value:', err));
            }
        } else {
            // Default flow
            updateQuoteValue({ quoteId: quoteId, newValue: newValue })
                .then(() => console.log(`✅ Quote ${quoteId} updated with Quote_Value__c = ${newValue}`))
                .catch(error => console.error('⚠ Error updating Quote Value:', error));
        }
    }

    handlePhaseChange(event) {
        const quoteId = event.target.dataset.id;
        const newPhase = event.detail.value;

        this.selectedQuotes = this.selectedQuotes.map(q => {
            if (q.Id === quoteId) {
                q.noOfPhases = newPhase;
            }
            return q;
        });

        updateQuotePhases({ quoteId: quoteId, newPhase: newPhase })
            .then(() => {
                console.log(`✅ Quote ${quoteId} updated with No_of_Phases__c: ${newPhase}`);
            })
            .catch(error => {
                console.error('⚠ Error updating quote phases:', error);
            });
    }        

    handleQuoteDateChange(event) {
        const quoteId = event.target.dataset.quoteId;
        const field = event.target.dataset.field; // "startDate" or "endDate"
        const value = event.target.value;

        this.selectedQuotes = this.selectedQuotes.map(q => {
            if (q.Id === quoteId) {
                if (field === 'startDate') {
                    q.Start_Date__c = value;
                } else if (field === 'endDate') {
                    q.CloseDate__c = value;
                }
            }
            return q;
        });

        console.log(`Quote ${quoteId} → ${field} updated to ${value}`);
    }
    
}