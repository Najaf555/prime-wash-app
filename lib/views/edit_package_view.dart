import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class EditPackageView extends StatefulWidget {
  final String packageId;
  final Map<String, dynamic>? packageData;

  const EditPackageView({super.key, required this.packageId, this.packageData});

  @override
  State<EditPackageView> createState() => _EditPackageViewState();
}

class _EditPackageViewState extends State<EditPackageView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _featureController = TextEditingController();
  final List<String> _features = [];
  bool _isLoading = false;
  int? _selectedFrequency;

  // Vehicle type editing variables
  List<Map<String, dynamic>> _vehicleTypes = [];
  List<Map<String, dynamic>> _editableVehicleTypesPrices = [];

  @override
  void initState() {
    super.initState();
    _loadPackageData();
    _loadVehicleTypes();
  }

  void _loadPackageData() {
    if (widget.packageData != null) {
      _nameController.text = widget.packageData!['name'] ?? '';
      _descController.text = widget.packageData!['description'] ?? '';
      _priceController.text = widget.packageData!['price']?.toString() ?? '';
      setState(() {
        _features.clear();
        _features.addAll(List<String>.from(widget.packageData!['features'] ?? []));
        
        // Load frequency value
        _selectedFrequency = widget.packageData!['frequency'];
        
        // Load vehicle types and prices for editing
        if (widget.packageData!['vehicleTypesPrices'] != null) {
          _editableVehicleTypesPrices = List<Map<String, dynamic>>.from(
            widget.packageData!['vehicleTypesPrices']
          );
        }
      });
    }
  }

  // Load available vehicle types for editing
  Future<void> _loadVehicleTypes() async {
    try {
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('vehicle_types')
          .get();
      
      setState(() {
        _vehicleTypes = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'id': doc.id,
            ...data,
          };
        }).toList();
        
        // Filter for active vehicle types and sort by name
        _vehicleTypes = _vehicleTypes
            .where((vehicleType) => vehicleType['isActive'] == true)
            .toList()
          ..sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));
      });
    } catch (e) {
      print('Error loading vehicle types: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading vehicle types: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }



  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _featureController.dispose();
    super.dispose();
  }

  void _addFeature() {
    if (_featureController.text.trim().isNotEmpty) {
      setState(() {
        _features.add(_featureController.text.trim());
        _featureController.clear();
      });
    }
  }

  void _removeFeature(int index) {
    setState(() {
      _features.removeAt(index);
    });
  }

  // Add new vehicle type and price
  void _addVehicleTypePrice() {
    showDialog(
      context: context,
      builder: (context) => _AddVehicleTypeDialog(
        vehicleTypes: _vehicleTypes,
        onAdd: (vehicleTypeId, vehicleTypeName, price) {
          setState(() {
            _editableVehicleTypesPrices.add({
              'vehicleTypeId': vehicleTypeId,
              'vehicleTypeName': vehicleTypeName,
              'price': price,
            });
          });
        },
      ),
    );
  }

  // Remove vehicle type and price
  void _removeVehicleTypePrice(int index) {
    setState(() {
      _editableVehicleTypesPrices.removeAt(index);
    });
  }

  // Edit existing vehicle type and price
  void _editVehicleTypePrice(int index) {
    final currentData = _editableVehicleTypesPrices[index];
    showDialog(
      context: context,
      builder: (context) => _EditVehicleTypeDialog(
        vehicleTypes: _vehicleTypes,
        currentVehicleTypeId: currentData['vehicleTypeId'],
        currentPrice: currentData['price'],
        onUpdate: (vehicleTypeId, vehicleTypeName, price) {
          setState(() {
            _editableVehicleTypesPrices[index] = {
              'vehicleTypeId': vehicleTypeId,
              'vehicleTypeName': vehicleTypeName,
              'price': price,
            };
          });
        },
      ),
    );
  }

  Future<void> _updatePackage() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        await FirebaseFirestore.instance.collection('packages').doc(widget.packageId).update({
          'name': _nameController.text.trim(),
          'description': _descController.text.trim(),
          'price': double.parse(_priceController.text.trim()),
          'frequency': _selectedFrequency,
          'features': _features,
          'vehicleTypesPrices': _editableVehicleTypesPrices,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Package updated successfully!'), backgroundColor: Colors.green),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update package: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Edit Package', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20.sp, color: Colors.white)),
        centerTitle: true,
        backgroundColor: const Color(0xFFF16726),
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Color(0xFFF16726)))
          : SingleChildScrollView(
              padding: EdgeInsets.all(20.w),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 24.h),
                    Text('Package Name', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
                    SizedBox(height: 8.h),
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: 'Enter package name',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                        prefixIcon: Icon(Icons.card_giftcard, color: Color(0xFFF16726)),
                        hintStyle: TextStyle(color: Colors.grey),
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      style: TextStyle(color: Colors.grey),
                      validator: (value) => value == null || value.isEmpty ? 'Please enter package name' : null,
                    ),
                    SizedBox(height: 18.h),
                    Text('Frequency (Days)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
                    SizedBox(height: 8.h),
                    DropdownButtonFormField<int>(
                      value: _selectedFrequency,
                      decoration: InputDecoration(
                        hintText: 'Select frequency',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                        prefixIcon: Icon(Icons.schedule, color: Color(0xFFF16726)),
                        hintStyle: TextStyle(color: Colors.grey),
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      style: TextStyle(color: Colors.grey),
                      items: List.generate(7, (index) {
                        final day = index + 1;
                        return DropdownMenuItem<int>(
                          value: day,
                          child: Text('$day ${day == 1 ? 'Day' : 'Days'}'),
                        );
                      }),
                      onChanged: (value) {
                        setState(() {
                          _selectedFrequency = value;
                        });
                      },
                      validator: (value) => value == null ? 'Please select frequency' : null,
                    ),
                    SizedBox(height: 18.h),
                    Text('Description', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
                    SizedBox(height: 8.h),
                    TextFormField(
                      controller: _descController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Enter description',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                        prefixIcon: Icon(Icons.description, color: Color(0xFFF16726)),
                        hintStyle: TextStyle(color: Colors.grey),
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      style: TextStyle(color: Colors.grey),
                      validator: (value) => value == null || value.isEmpty ? 'Please enter description' : null,
                    ),
                    SizedBox(height: 18.h),
                    Text('Price', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
                    SizedBox(height: 8.h),
                    TextFormField(
                      controller: _priceController,
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        hintText: 'Enter price',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                        prefixIcon: Icon(Icons.attach_money, color: Color(0xFFF16726)),
                        hintStyle: TextStyle(color: Colors.grey),
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      style: TextStyle(color: Colors.grey),
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Please enter price';
                        final price = double.tryParse(value);
                        if (price == null || price < 0) return 'Invalid price';
                        return null;
                      },
                    ),
                    SizedBox(height: 18.h),
                    Text('Features', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _featureController,
                            decoration: InputDecoration(
                              hintText: 'Add a feature',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                              prefixIcon: Icon(Icons.add, color: Color(0xFFF16726)),
                              hintStyle: TextStyle(color: Colors.grey),
                              labelStyle: TextStyle(color: Colors.grey),
                            ),
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        ElevatedButton(
                          onPressed: _addFeature,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF16726),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                          ),
                          child: Text('Add', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                    if (_features.isNotEmpty) ...[
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Current Features:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp)),
                            SizedBox(height: 8.h),
                            ...List.generate(_features.length, (index) => Padding(
                              padding: EdgeInsets.only(bottom: 4.h),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle, color: Colors.green, size: 16.w),
                                  SizedBox(width: 8.w),
                                  Expanded(child: Text(_features[index])),
                                  IconButton(
                                    icon: Icon(Icons.remove_circle, color: Colors.red, size: 16.w),
                                    onPressed: () => _removeFeature(index),
                                  ),
                                ],
                              ),
                            )),
                          ],
                        ),
                      ),
                    ],
                    
                                         // Vehicle Types & Prices Section
                     SizedBox(height: 24.h),
                     Text('Vehicle Types & Prices', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
                     SizedBox(height: 8.h),
                     
                     // Display editable vehicle types and prices
                     if (_editableVehicleTypesPrices.isNotEmpty) ...[
                       Container(
                         padding: EdgeInsets.all(12.w),
                         decoration: BoxDecoration(
                           border: Border.all(color: Colors.grey.shade300),
                           borderRadius: BorderRadius.circular(8.r),
                         ),
                         child: Column(
                           crossAxisAlignment: CrossAxisAlignment.start,
                           children: [
                             Text('Current Vehicle Types & Prices:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp)),
                             SizedBox(height: 8.h),
                             ...List.generate(
                               _editableVehicleTypesPrices.length, 
                               (index) {
                                 final vehicleTypeData = _editableVehicleTypesPrices[index];
                                 final vehicleType = _vehicleTypes.firstWhere(
                                   (vt) => vt['id'] == vehicleTypeData['vehicleTypeId'],
                                   orElse: () => {'name': 'Unknown Vehicle Type'},
                                 );
                                 final vehicleTypeName = vehicleType['name'] ?? 'Unknown Vehicle Type';
                                 final price = vehicleTypeData['price']?.toString() ?? '0.0';
                                 
                                 return Padding(
                                   padding: EdgeInsets.only(bottom: 8.h),
                                   child: Container(
                                     padding: EdgeInsets.all(8.w),
                                     decoration: BoxDecoration(
                                       color: Colors.blue.shade50,
                                       borderRadius: BorderRadius.circular(6.r),
                                       border: Border.all(color: Colors.blue.shade200),
                                     ),
                                     child: Row(
                                       children: [
                                         Icon(Icons.directions_car, color: Colors.blue.shade700, size: 18.w),
                                         SizedBox(width: 8.w),
                                         Expanded(
                                           child: Column(
                                             crossAxisAlignment: CrossAxisAlignment.start,
                                             children: [
                                               Text(
                                                 vehicleTypeName,
                                                 style: TextStyle(
                                                   fontWeight: FontWeight.w600,
                                                   fontSize: 14.sp,
                                                   color: Colors.blue.shade800,
                                                 ),
                                               ),
                                               Text(
                                                 'Price: \$$price',
                                                 style: TextStyle(
                                                   fontSize: 12.sp,
                                                   color: Colors.blue.shade600,
                                                 ),
                                               ),
                                             ],
                                           ),
                                         ),
                                         SizedBox(width: 8.w),
                                         IconButton(
                                           onPressed: () => _editVehicleTypePrice(index),
                                           icon: Icon(Icons.edit, color: Colors.orange, size: 18.w),
                                           tooltip: 'Edit',
                                         ),
                                         IconButton(
                                           onPressed: () => _removeVehicleTypePrice(index),
                                           icon: Icon(Icons.delete, color: Colors.red, size: 18.w),
                                           tooltip: 'Remove',
                                         ),
                                       ],
                                     ),
                                   ),
                                 );
                               },
                             ),
                           ],
                         ),
                       ),
                     ] else ...[
                       Container(
                         padding: EdgeInsets.all(12.w),
                         decoration: BoxDecoration(
                           border: Border.all(color: Colors.grey.shade300),
                           borderRadius: BorderRadius.circular(8.r),
                         ),
                         child: Text(
                           'No vehicle types configured for this package',
                           style: TextStyle(
                             color: Colors.grey.shade600,
                             fontSize: 14.sp,
                             fontStyle: FontStyle.italic,
                           ),
                         ),
                       ),
                     ],
                    
                    SizedBox(height: 32.h),
                    SizedBox(
                      width: double.infinity,
                      height: 48.h,
                      child: ElevatedButton.icon(
                        icon: Icon(Icons.update, size: 22.w),
                        label: Text('Update Package', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF16726),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                        ),
                        onPressed: _isLoading ? null : _updatePackage,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
} 

// Dialog for adding new vehicle type and price
class _AddVehicleTypeDialog extends StatefulWidget {
  final List<Map<String, dynamic>> vehicleTypes;
  final Function(String vehicleTypeId, String vehicleTypeName, double price) onAdd;

  const _AddVehicleTypeDialog({
    required this.vehicleTypes,
    required this.onAdd,
  });

  @override
  State<_AddVehicleTypeDialog> createState() => _AddVehicleTypeDialogState();
}

class _AddVehicleTypeDialogState extends State<_AddVehicleTypeDialog> {
  String? _selectedVehicleType;
  final TextEditingController _priceController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add Vehicle Type & Price'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Vehicle Type Dropdown
          DropdownButtonFormField<String>(
            value: _selectedVehicleType,
            decoration: InputDecoration(
              labelText: 'Vehicle Type',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            items: widget.vehicleTypes.map((vehicleType) {
              return DropdownMenuItem<String>(
                value: vehicleType['id'],
                child: Text(vehicleType['name'] ?? 'Unknown'),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedVehicleType = value;
              });
            },
            validator: (value) => value == null ? 'Please select a vehicle type' : null,
          ),
          SizedBox(height: 16.h),
          
          // Price Input
          TextFormField(
            controller: _priceController,
            decoration: InputDecoration(
              labelText: 'Price',
              prefixText: '\$',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter a price';
              final price = double.tryParse(value);
              if (price == null || price <= 0) return 'Please enter a valid price';
              return null;
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_selectedVehicleType != null && _priceController.text.isNotEmpty) {
              final selectedVehicle = widget.vehicleTypes.firstWhere(
                (vt) => vt['id'] == _selectedVehicleType,
              );
              final vehicleTypeName = selectedVehicle['name'] ?? 'Unknown';
              final price = double.parse(_priceController.text);
              
              widget.onAdd(_selectedVehicleType!, vehicleTypeName, price);
              Navigator.pop(context);
            }
          },
          child: Text('Add'),
        ),
      ],
    );
  }
}

// Dialog for editing existing vehicle type and price
class _EditVehicleTypeDialog extends StatefulWidget {
  final List<Map<String, dynamic>> vehicleTypes;
  final String currentVehicleTypeId;
  final double currentPrice;
  final Function(String vehicleTypeId, String vehicleTypeName, double price) onUpdate;

  const _EditVehicleTypeDialog({
    required this.vehicleTypes,
    required this.currentVehicleTypeId,
    required this.currentPrice,
    required this.onUpdate,
  });

  @override
  State<_EditVehicleTypeDialog> createState() => _EditVehicleTypeDialogState();
}

class _EditVehicleTypeDialogState extends State<_EditVehicleTypeDialog> {
  late String _selectedVehicleType;
  late TextEditingController _priceController;

  @override
  void initState() {
    super.initState();
    _selectedVehicleType = widget.currentVehicleTypeId;
    _priceController = TextEditingController(text: widget.currentPrice.toString());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Edit Vehicle Type & Price'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Vehicle Type Dropdown
          DropdownButtonFormField<String>(
            value: _selectedVehicleType,
            decoration: InputDecoration(
              labelText: 'Vehicle Type',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            items: widget.vehicleTypes.map((vehicleType) {
              return DropdownMenuItem<String>(
                value: vehicleType['id'],
                child: Text(vehicleType['name'] ?? 'Unknown'),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedVehicleType = value!;
              });
            },
          ),
          SizedBox(height: 16.h),
          
          // Price Input
          TextFormField(
            controller: _priceController,
            decoration: InputDecoration(
              labelText: 'Price',
              prefixText: '\$',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter a price';
              final price = double.tryParse(value);
              if (price == null || price <= 0) return 'Please enter a valid price';
              return null;
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_priceController.text.isNotEmpty) {
              final selectedVehicle = widget.vehicleTypes.firstWhere(
                (vt) => vt['id'] == _selectedVehicleType,
              );
              final vehicleTypeName = selectedVehicle['name'] ?? 'Unknown';
              final price = double.parse(_priceController.text);
              
              widget.onUpdate(_selectedVehicleType, vehicleTypeName, price);
              Navigator.pop(context);
            }
          },
          child: Text('Update'),
        ),
      ],
    );
  }
} 