import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddPackageView extends StatefulWidget {
  const AddPackageView({super.key});

  @override
  State<AddPackageView> createState() => _AddPackageViewState();
}

class _AddPackageViewState extends State<AddPackageView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _packagePriceController = TextEditingController();
  final TextEditingController _vehiclePriceController = TextEditingController();
  final TextEditingController _featureController = TextEditingController();
  final List<String> _features = [];

  // Vehicle type related variables
  List<Map<String, dynamic>> _vehicleTypes = [];
  String? _selectedVehicleType;
  bool _isLoadingVehicleTypes = false;
  
  // Selected vehicle types and prices list
  List<Map<String, dynamic>> _selectedVehicleTypesPrices = [];

  @override
  void initState() {
    super.initState();
    _loadVehicleTypes();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _packagePriceController.dispose();
    _vehiclePriceController.dispose();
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

  void _addVehicleTypePrice() {
    if (_selectedVehicleType != null && _vehiclePriceController.text.trim().isNotEmpty) {
      final selectedVehicle = _vehicleTypes.firstWhere(
        (vt) => vt['id'] == _selectedVehicleType,
        orElse: () => {},
      );
      
      if (selectedVehicle.isNotEmpty) {
        // Check if this vehicle type is already added
        bool alreadyExists = _selectedVehicleTypesPrices.any(
          (item) => item['vehicleTypeId'] == _selectedVehicleType,
        );
        
        if (!alreadyExists) {
          setState(() {
            _selectedVehicleTypesPrices.add({
              'vehicleTypeId': _selectedVehicleType,
              'vehicleTypeName': selectedVehicle['name'],
              'price': double.tryParse(_vehiclePriceController.text.trim()) ?? 0.0,
            });
            
            // Clear selections after adding
            _selectedVehicleType = null;
            _vehiclePriceController.clear();
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('This vehicle type is already added!'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select a vehicle type and enter a price'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _removeVehicleTypePrice(int index) {
    setState(() {
      _selectedVehicleTypesPrices.removeAt(index);
    });
  }

  Future<void> _loadVehicleTypes() async {
    setState(() {
      _isLoadingVehicleTypes = true;
    });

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
        
        // Filter active vehicle types and sort by name locally
        _vehicleTypes = _vehicleTypes
            .where((vehicleType) => vehicleType['isActive'] == true)
            .toList()
          ..sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));
        
        _isLoadingVehicleTypes = false;
      });
    } catch (e) {
      print('Error loading vehicle types: $e');
      setState(() {
        _isLoadingVehicleTypes = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading vehicle types: $e'), backgroundColor: Colors.red),
      );
    }
  }



  Future<void> _savePackage() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedVehicleTypesPrices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please add at least one vehicle type with price'), backgroundColor: Colors.red),
        );
        return;
      }
      
      try {
        await FirebaseFirestore.instance.collection('packages').add({
          'name': _nameController.text.trim(),
          'description': _descController.text.trim(),
          'price': double.tryParse(_packagePriceController.text.trim()) ?? 0.0,
          'features': _features,
          'vehicleTypesPrices': _selectedVehicleTypesPrices,
          'createdAt': FieldValue.serverTimestamp(),
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Package saved to Firebase!')),
        );
        Navigator.pop(context);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save package: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Add Package', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20.sp, color: Colors.white)),
        centerTitle: true,
        backgroundColor: const Color(0xFFF16726),
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            onPressed: _loadVehicleTypes,
            icon: Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh Vehicle Types',
          ),
        ],
      ),
      body: SingleChildScrollView(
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
              Text('Package Price', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
              SizedBox(height: 8.h),
              TextFormField(
                controller: _packagePriceController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: 'Enter package price',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                  prefixIcon: Icon(Icons.attach_money, color: Color(0xFFF16726)),
                  hintStyle: TextStyle(color: Colors.grey),
                  labelStyle: TextStyle(color: Colors.grey),
                ),
                style: TextStyle(color: Colors.grey),
                validator: (value) => value == null || value.isEmpty ? 'Please enter package price' : null,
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
                      Text('Added Features:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp)),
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
               SizedBox(height: 32.h), // Increased spacing between Features and Vehicle Type
               SizedBox(height: 18.h), // Spacing after Vehicle Type
               // Vehicle Type and Price Section Header
               Text('Vehicle Types & Pricing', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp, color: Color(0xFFF16726))),
               SizedBox(height: 8.h),
               Row(
                 children: [
                   // Vehicle Type Section
                   Expanded(
                     flex: 2,
                     child: Container(
                       decoration: BoxDecoration(
                         border: Border.all(color: Colors.grey.shade400),
                         borderRadius: BorderRadius.circular(12.r),
                       ),
                       child: DropdownButtonFormField<String>(
                         value: _selectedVehicleType,
                         isExpanded: true,
                         menuMaxHeight: 250.h,
                         decoration: InputDecoration(
                           contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                           border: InputBorder.none,
                           prefixIcon: Icon(Icons.directions_car, color: Color(0xFFF16726)),
                           hintText: 'Select vehicle type',
                           hintStyle: TextStyle(color: Colors.grey),
                         ),
                         style: TextStyle(color: Colors.grey),
                                                      onChanged: (String? newValue) {
                               setState(() {
                                 _selectedVehicleType = newValue;
                                 // Clear price field when vehicle type changes
                                 _vehiclePriceController.clear();
                               });
                             },
                         items: _isLoadingVehicleTypes
                             ? [
                                 DropdownMenuItem<String>(
                                   value: null,
                                   child: Container(
                                     padding: EdgeInsets.symmetric(horizontal: 8.w),
                                     child: Text('Loading vehicle types...', style: TextStyle(color: Colors.grey)),
                                   ),
                                 ),
                               ]
                             : _vehicleTypes.map<DropdownMenuItem<String>>((Map<String, dynamic> vehicleType) {
                                 return DropdownMenuItem<String>(
                                   value: vehicleType['id'],
                                   child: Container(
                                     padding: EdgeInsets.symmetric(horizontal: 8.w),
                                     child: Text(
                                       vehicleType['name'] ?? 'Unknown',
                                       style: TextStyle(color: Colors.grey),
                                       overflow: TextOverflow.ellipsis,
                                     ),
                                   ),
                                 );
                               }).toList(),
                       ),
                     ),
                   ),
                   SizedBox(width: 8.w), // Spacing between Vehicle Type and Price
                   // Vehicle Price Section
                   Expanded(
                     flex: 1,
                     child: TextFormField(
                       controller: _vehiclePriceController,
                       keyboardType: TextInputType.numberWithOptions(decimal: true),
                       decoration: InputDecoration(
                         hintText: 'Enter vehicle price',
                         border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                         prefixIcon: Icon(Icons.attach_money, color: Color(0xFFF16726)),
                         hintStyle: TextStyle(color: Colors.grey),
                         labelStyle: TextStyle(color: Colors.grey),
                       ),
                       style: TextStyle(color: Colors.grey),
                     ),
                   ),
                   SizedBox(width: 8.w), // Spacing between Price and Add button
                   // Add Button
                   ElevatedButton(
                     onPressed: _addVehicleTypePrice,
                     style: ElevatedButton.styleFrom(
                       backgroundColor: const Color(0xFFF16726),
                       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                       padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                     ),
                     child: Text('Add', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                   ),
                 ],
               ),
               // Display selected vehicle types and prices
               if (_selectedVehicleTypesPrices.isNotEmpty) ...[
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
                       Text('Added Vehicle Types & Prices:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp)),
                       SizedBox(height: 8.h),
                       ...List.generate(_selectedVehicleTypesPrices.length, (index) {
                         final item = _selectedVehicleTypesPrices[index];
                         return Padding(
                           padding: EdgeInsets.only(bottom: 4.h),
                           child: Row(
                             children: [
                               Icon(Icons.directions_car, color: Color(0xFFF16726), size: 16.w),
                               SizedBox(width: 8.w),
                               Expanded(
                                 child: Text('${item['vehicleTypeName']} - \$${item['price'].toStringAsFixed(2)}'),
                               ),
                               IconButton(
                                 icon: Icon(Icons.remove_circle, color: Colors.red, size: 16.w),
                                 onPressed: () => _removeVehicleTypePrice(index),
                               ),
                             ],
                           ),
                         );
                       }),
                     ],
                   ),
                 ),
               ],
               SizedBox(height: 24.h), // Spacing after the row
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton.icon(
                  icon: Icon(Icons.save_alt, size: 22.w),
                  label: Text('Save Package', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF16726),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                  onPressed: _savePackage,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
