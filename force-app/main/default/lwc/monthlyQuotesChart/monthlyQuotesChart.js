import { LightningElement, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import chartjs from '@salesforce/resourceUrl/ChartJS';
import getMonthlyQuoteChartData from '@salesforce/apex/MonthlyQuoteChartController.getMonthlyQuoteChartData';
import getSubmissionTargetRevenue from '@salesforce/apex/MonthlyQuoteChartController.getSubmissionTargetRevenue';
import updateSubmissionTargetRevenue from '@salesforce/apex/MonthlyQuoteChartController.updateSubmissionTargetRevenue';

export default class MonthlyQuoteChart extends LightningElement {
    chart;
    chartJsInitialized = false;
    @track chartData = [];
    @track targetRevenue = 0;

    renderedCallback() {
        if (this.chartJsInitialized) return;
        this.chartJsInitialized = true;

        loadScript(this, chartjs)
            .then(() => this.loadDataAndRenderChart())
            .catch(error => console.error('Chart.js load error:', error));
    }

    loadDataAndRenderChart() {
        Promise.all([getMonthlyQuoteChartData(), getSubmissionTargetRevenue()])
            .then(([data, target]) => {
                this.chartData = data;
                this.targetRevenue = target;
                this.renderChart();
            })
            .catch(error => console.error('Apex error:', error));
    }

    renderChart() {
        const canvas = this.template.querySelector('canvas.monthly-chart');
        const ctx = canvas.getContext('2d');

        const labels = this.chartData.map(row => row.monthLabel);
        const values = this.chartData.map(row => row.totalQuoteValue);
        const quoteNames = this.chartData.map(row => row.quoteNames || []);
        const targetValue = this.targetRevenue;

        if (this.chart) {
            this.chart.destroy();
        }

        this.chart = new Chart(ctx, {
            type: 'bar',
            data: {
                labels,
                datasets: [
                    {
                        label: 'Quotes Submitted',
                        data: values,
                        backgroundColor: '#4c9aff',
                        borderRadius: 5,
                        order: 1
                    },
                    {
                        label: 'Target Revenue',
                        data: Array(values.length).fill(targetValue),
                        type: 'line',
                        borderColor: 'red',
                        borderDash: [5, 5],
                        borderWidth: 2,
                        fill: false,
                        pointRadius: 0,
                        order: 0
                    }
                ]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: { position: 'top' },
                    tooltip: {
                        mode: 'index',
                        intersect: false,
                        callbacks: {
                            label: (context) => {
                                if (context.dataset.label === 'Quotes Submitted') {
                                    let monthQuotes = quoteNames[context.dataIndex] || [];
                                    // First line → total value
                                    let lines = [`$${context.formattedValue}`];
                                    // Add each quote name on a new line
                                    monthQuotes.forEach(q => lines.push(`• ${q}`));
                                    return lines;
                                }
                                return `${context.dataset.label}: $${context.formattedValue}`;
                            }
                        }
                    }
                },
                scales: {
                    x: {
                        ticks: { font: { size: 13 } },
                        grid: { display: false }
                    },
                    y: {
                        beginAtZero: true,
                        ticks: {
                            font: { size: 13 },
                            callback: val => `$${val.toLocaleString()}`
                        },
                        title: {
                            display: true,
                            text: 'Progress Payments'
                        }
                    }
                }
            }
        });
    }

    handleTargetChange(event) {
        this.targetRevenue = event.target.value;
    }

    saveTargetRevenue() {
        const newTarget = parseFloat(this.targetRevenue);

        updateSubmissionTargetRevenue({ targetRevenue: newTarget })
            .then(() => {
                if (this.chart) {
                    const targetDataset = this.chart.data.datasets.find(ds => ds.label === 'Target Revenue');
                    if (targetDataset) {
                        targetDataset.data = this.chart.data.labels.map(() => newTarget);
                    }
                    this.chart.update();
                }
            })
            .catch(error => console.error('Error saving target:', error));
    }
}