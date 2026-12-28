import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import authRoutes from './routes/auth';
import shiftRoutes from './routes/shifts';
import productRoutes from './routes/products';
import transactionRoutes from './routes/transactions';
import webhookRoutes from './routes/webhooks';
import expenseRoutes from './routes/expenses';
import reportRoutes from './routes/reports';
import userRoutes from './routes/users';
import printerRoutes from './routes/printers';
import categoryRoutes from './routes/categories';
import settingsRoutes from './routes/settings';

const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json());

app.get('/api/health', (_req, res) => {
  res.json({ status: 'ok', service: 'pos-backend' });
});

app.use('/api/auth', authRoutes);
app.use('/api/shifts', shiftRoutes);
app.use('/api/products', productRoutes);
app.use('/api/transactions', transactionRoutes);
app.use('/api/webhooks', webhookRoutes);
app.use('/api/expenses', expenseRoutes);
app.use('/api/reports', reportRoutes);
app.use('/api/users', userRoutes);
app.use('/api/printers', printerRoutes);
app.use('/api/categories', categoryRoutes);
app.use('/api/settings', settingsRoutes);

export default app;
