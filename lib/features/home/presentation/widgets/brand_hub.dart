import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/features/home/domain/brand_model.dart';

class BrandHub extends StatelessWidget {
  final List<BrandModel> brands;
  final String? selectedBrandId;
  final ValueChanged<String?> onBrandSelected;

  const BrandHub({
    super.key,
    required this.brands,
    required this.selectedBrandId,
    required this.onBrandSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: brands.length + 1,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isSelected = selectedBrandId == null;
            return MotionSpringTap(
              onTap: () => onBrandSelected(null),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? DigiTheme.inkPrimary : DigiTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? DigiTheme.inkPrimary : DigiTheme.borderSubtle,
                  ),
                ),
                child: Text(
                  'Semua Merek',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : DigiTheme.inkSecondary,
                  ),
                ),
              ),
            );
          }

          final brand = brands[index - 1];
          final isSelected = selectedBrandId == brand.id;

          return MotionSpringTap(
            onTap: () => onBrandSelected(brand.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? DigiTheme.inkPrimary : DigiTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? DigiTheme.inkPrimary : DigiTheme.borderSubtle,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    brand.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : DigiTheme.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
