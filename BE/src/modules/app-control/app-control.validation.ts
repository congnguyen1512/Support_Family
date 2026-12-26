import { z } from 'zod';

const packageName = z.string().trim().min(1).max(255);

export const reportAppsSchema = z.object({
  usage_date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  device_name: z.string().trim().max(120),
  os_version: z.string().trim().max(60),
  usage_access: z.boolean(),
  overlay_access: z.boolean(),
  apps: z
    .array(
      z.object({
        package_name: packageName,
        label: z.string().trim().min(1).max(120),
        minutes_today: z.number().int().min(0).max(1440),
      }),
    )
    .max(500),
});

export const updateAppRuleSchema = z
  .object({
    package_name: packageName,
    blocked: z.boolean().optional(),
    daily_limit_minutes: z.number().int().min(1).max(1440).nullable().optional(),
  })
  .refine(
    (value) =>
      value.blocked !== undefined || value.daily_limit_minutes !== undefined,
    { message: 'Chưa có thay đổi nào' },
  );

export const updateDeviceSchema = z.object({ paused: z.boolean() });

export type ReportAppsInput = z.infer<typeof reportAppsSchema>;
export type UpdateAppRuleInput = z.infer<typeof updateAppRuleSchema>;
