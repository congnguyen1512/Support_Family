import { Router } from 'express';
import { authMiddleware } from '../../middlewares/auth.middleware';
import { AppControlController } from './app-control.controller';

const router = Router();
const controller = new AppControlController();

router.put('/app-control/report', authMiddleware, controller.report.bind(controller));
router.get('/app-control/:memberUid', authMiddleware, controller.get.bind(controller));
router.patch('/app-control/:memberUid/app', authMiddleware, controller.updateRule.bind(controller));
router.patch('/app-control/:memberUid/device', authMiddleware, controller.setPaused.bind(controller));

export default router;
